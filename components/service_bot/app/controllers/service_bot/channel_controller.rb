# frozen_string_literal: true
class ServiceBot::ChannelController < ::ApplicationController
  include ServiceBot::MessageHelper
  include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

  wrap_parameters false
  skip_before_action :check_privilege, :set_current_account

  # For now - these before_actions expect no shard / account context
  # ideally should separate the dependencies of a controller action within the underlying service classes
  # They have no business of defining whether a route needs to be run on replica/primary
  before_action :auth_check, :set_request_handler, prepend: true

  before_action :retrieve_account
  before_action :set_current_user, only: :message
  before_action :track_metrics
  before_action :set_locale, if: -> { Account.current.msteams_v2_account? }
  before_action :va_testing_access_valid?, if: -> { Account.current.chat_ai_agent_studio_enabled? }

  def message
    Rails.logger.info('Start processing channels request ')
    handle_freddy_trace
    response = @req_handler.execute
    Rails.logger.info("RESPONSE: #{response.to_json}")
    if @req_handler.response_type == :json
      render json: response
    else
      head :accepted
    end
  end

  private

  def track_metrics
    VirtualAgent::Metrics.new(type: metrics_action_id, params: params, source: :ms_teams).call
  end

  def metrics_action_id
    action || task_action || freddy_ui_action || event
  end

  def handle_freddy_trace
    return if chat_ai_agent_deployed_in_account_level?
    ServiceBot::Services::FreddyTraceHandler.new(params: params).call
  end

  def select_shard(&block)
    begin
      Sharding.admin_select_shard_of(account_id) do
          yield
      end
    rescue ActiveRecord::RecordNotFound => e
      Rails.logger "Exception thrown: #{e}"
      NewRelic::Agent.notice_error(e)
      respond_to do |format|
        format.json { head 404 }
      end
    end
  end

  def set_current_user
    return if active_user?
    user ? inactive_user_msg : sync_email
  end

  def active_user?
    user && user.active_user? && user.make_current
  end

  def inactive_user_msg
    error_message_to_channels(error: I18n.t('answer_bot.inactive_user', host: @account.full_url))
    head :accepted
  end

  def user
    @_user ||= Account.current.user_emails.user_for_email(user_email)
  end

  def user_email
    params[:emailId] || params.dig(:meta, :emailId) || params.dig(:appUser, :profile, :profileUniqueId)
  end

  def retrieve_account
    Rails.logger.info(" Recieved request from channels. Params:  #{params}")
    @account = Account.fetch_by_id(account_id)
    render json: { error: 'Account Not Found' }, status: :not_found and return unless @account
    @account.make_current
    @account.main_portal_from_cache.make_current
    Rails.logger.info(" Current account from channels: #{@account.id}")
  end

  def account_id
    params.dig(:client, :accountId) || params[:account_id] || params.dig(:meta, :accountId) || params.dig(:client, :account_id)
  rescue => e
    raise(e, "Cannot parse account_id from params for event: #{params[:event]}")
  end

  def auth_check
    authenticate_or_request_with_http_basic do |username, password|
      password_hash = Digest::SHA2.hexdigest(password)
      username == AppConfig[:freshchannel][:username] && password_hash == Digest::SHA2.hexdigest(AppConfig[:freshchannel][:password])
    end
  end

  def set_request_handler
    @req_handler = ServiceBot::Services::RequestHandler.new(params)
  end

  def current_account
    @account || (
      retrieve_account
      @account
    )
  end

  def current_portal
    current_account
    Portal.current
  end

  # EmailSync is already handled in v2 by listening to msteam events. Mismatch here refers that email was updated in msteams but the FS email is outdated which occurs in v1 and FS need to manually call the API to get the email in sync with msteams
  def sync_email
    error_message_to_channels(error: I18n.t('answer_bot.try_again'))
    IntegrationServices::Services::Freshchannel::EmailSync.new(params: params).call if msteams_v1?
    head :accepted
  end

  def action
    params.dig(:message, :content, :payLoad, :action)
  end

  def task_action
    params.dig(:task_action) || params.dig(:teamsPayload, :task_action) || params.dig(:commandId)
  end

  def freddy_ui_action
    params.dig(:message, :content, :payLoad, :freddy_ui_action)
  end

  def event
    params['event']
  end

  def msteams_v1?
    current_account.installed_app_data(:msteams)[:configs][:inputs]['version'].nil?
  end

  def va_testing_access_valid?
    return if va_testing_access_validator.valid?

    notify_user_not_in_testing_group
  end

  def va_testing_access_validator
    ServiceBot::Validators::VaTestingAccessValidator.new(params)
  end

  def notify_user_not_in_testing_group
    channel_type = params[:channelType].presence || params[:channel_type]
    error_message = I18n.t(::ServiceBot::ChannelConstants::ERRORS[channel_type.to_sym][:test_mode_access_denied], user_name: User.current.first_name)
    error_message_to_channels(error: error_message)
    head :accepted
  end
end
