class Integrations::SlackV2Controller < Integrations::OauthController

  include Integrations::Marketplace::LayoutHelper

  ssl_required :create_ticket

  skip_before_action :check_privilege, :verify_authenticity_token, :check_day_pass_usage, only: [:create_ticket]
  before_action :build_installed_app, only: [:new, :install, :add_slack_agent]
  before_action :load_installed_app, only: [:edit, :update, :create_ticket]
  before_action :build_installed_app_configs, only: [:install, :update]
  before_action :check_slash_token, :check_direct_channel, :check_remote_user, only: [:create_ticket]
  before_action :init_slack_obj, only: [:edit, :update]

  skip_around_action :select_shard, only: :create_ticket
  prepend_around_action :select_shard_slack, only: :create_ticket
  skip_before_action :check_session, raise: false

  APP_NAME = Integrations::Constants::APP_NAMES[:slack_v2]

  def oauth
    redirect_to "#{AppConfig['integrations_url'][Rails.env]}/auth/slack?origin=id%3D#{current_account.id}%26portal_id%3D#{current_portal.id}%26user_id%3D#{current_user.id}"
  end

  def new
    begin
      @installed_app.configs[:inputs]["oauth_token"] = get_oauth_configs(false)['oauth_token'] 
      init_slack_obj
      return if get_auth_info[:auth_info].nil?
      @installed_app.configs[:inputs]["team_id"] = get_auth_info[:auth_info]['team_id']
      @installed_app.configs[:inputs]["user_id"] = get_auth_info[:auth_info]['user_id']
      @installed_app.configs[:inputs]["enterprise_id"] = get_enterprise_id
      populate_channels
      return if validate_and_construct_fields.blank?
      @action = 'install'.freeze
      render_slack_settings
    rescue => e
      NewRelic::Agent.notice_error(e)
      flash[:error] = t(:'flash.application.install.error')
      redirect_to integrations_applications_path
    end
  end

  def add_slack_agent
    begin
      token = get_oauth_configs['oauth_token']
      @installed_app.configs[:inputs]["oauth_token"] = token
      init_slack_obj
      load_installed_app
      return if @installed_app.blank? || get_auth_info[:auth_info].nil?
      raise "Invalid slack token" if get_auth_info[:auth_info]['team_id'] != @installed_app.configs_team_id || !@installed_app.configs_allow_slash_command
      create_or_update_user_cred current_user, get_auth_info[:auth_info]["user_id"], {"oauth_token" => token}
      flash[:notice] = "#{t('integrations.slack_v2.message.slack_token_success')}"
    rescue => e
      flash[:error] = "#{t('integrations.slack_v2.message.slack_token_failure')}"
    end
    redirect_to edit_profile_path(current_user)
  end

  def install
    begin
      app_configs = get_oauth_configs
      @installed_app.configs[:inputs]["oauth_token"] = app_configs['oauth_token']
      @installed_app.configs[:inputs]["bot_token"] = app_configs['bot_token']
      @installed_app.save!
      create_or_update_user_cred current_user, params["configs"]["user_id"], {"oauth_token" => app_configs['oauth_token']}
      flash[:notice] = t(:'flash.application.install.success')
    rescue => e
      NewRelic::Agent.notice_error(e)
      flash[:error] = @installed_app.errors.any? ? @installed_app.errors[:base] : t(:'flash.application.install.error')
    end
    redirect_to integrations_applications_path
  end

  def edit
    populate_channels
    return if validate_and_construct_fields.blank?
    @action = "update"
    render_slack_settings
  end

  def create_ticket
    options = {
      :act_hash => {
        :user_slack_token => params[:text] || nil,
        :user_id => params["user_id"],
        :user_name => params["user_name"],
        :channel_id => params["channel_id"],
        :time => Time.now.utc.to_f
      },
      :operation_name => "slack".freeze,
      :operation_event => "create_ticket".freeze
    }
    #Integrations::IntegrationsWorker.perform_async(options) 
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::SlackWorker,options)
    render :json => { :text => "#{t('integrations.slack_v2.message.action_queued')}"}
  end

  private
    def load_installed_app
      @installed_app = current_account.installed_app_data(:slack)
      if @installed_app.blank?
        flash[:error] = "#{t('integrations.slack_v2.message.no_app_found')}" 
        if action == :add_slack_agent
          redirect_to  edit_profile_path(current_user) and return
        else
          redirect_to integrations_applications_path and return
        end
      end
    end

    def init_slack_obj payload=nil
      @slack_obj = IntegrationServices::Services::SlackService.new(@installed_app, payload, {:user_agent => request.user_agent})
    end

    def render_slack_settings
      render :template => "integrations/applications/slack_v2_settings"
    end

    def build_installed_app_configs
      @installed_app.configs[:inputs]["send_notification"] = @installed_app.configs[:inputs]["allow_slash_command"] ^ params["configs"]["allow_slash_command"].to_bool
      @installed_app.configs[:inputs]["public_channels"] = params["configs"]["public_channels"] || []
      @installed_app.configs[:inputs]["public_labels"] = params["configs"]["public_labels"]
      @installed_app.configs[:inputs]["private_channels"] = params["configs"]["private_channels"] || []
      @installed_app.configs[:inputs]["private_labels"] = params["configs"]["private_labels"]
      @installed_app.configs[:inputs]["allow_dm"] = params["configs"]["allow_dm"].to_bool
      @installed_app.configs[:inputs]["allow_slash_command"] = params["configs"]["allow_slash_command"].to_bool
      @installed_app.configs[:inputs]["team_id"] = params["configs"]["team_id"]
      @installed_app.configs[:inputs]["enterprise_id"] = params["configs"]["enterprise_id"]
    end

    def check_slash_token
      if params["token"] != Integrations::OAUTH_CONFIG_HASH["slack"]["slash_command_token"] || !@installed_app.configs_allow_slash_command
        render :json => { :text => "#{t('integrations.slack_v2.message.disable_slash_command')}" } and return
      end
    end

    def check_direct_channel
      if params[:channel_name] != "directmessage"
        render :json => { :text => "#{t('integrations.slack_v2.message.invalid_channel')}" } and return
      end
    end

    def check_remote_user
      user_cred = @installed_app.user_credentials.find_by(remote_user_id: params[:user_id])
      if user_cred.blank? || user_cred.auth_info["oauth_token"].blank?
        render :json => { :text => "#{t('integrations.slack_v2.message.missing_remote_token')}" } and return
      end
    end

    def populate_channels
      @all_channels = @slack_obj.receive_channels
    end

    def validate_and_construct_fields
      if @all_channels[:error].present?
        error_message = @all_channels[:error_message]
        flash[:error] = "#{t('integrations.slack_v2.message.report_error')} : #{error_message}"
        redirect_to integrations_applications_path and return false
      end
      construct_fields
    end

    def construct_fields
      channels, groups = {}, {}
      unless @all_channels[:channels].blank?
        @all_channels[:channels][:public].each do |channel_hash|
          channels[channel_hash["id"]] = channel_hash["name"]
        end
        @all_channels[:channels][:private].each do |channel_hash|
          groups[channel_hash["id"]] = channel_hash["name"]
        end
      end
      @fields = { "public_channels" => channels, "private_channels" => groups}
    end

    def create_or_update_user_cred user, remote_user_id, params
      user_credential = @installed_app.user_credentials.find_by(user_id: user.id)
      unless user_credential
        user_credential = @installed_app.user_credentials.build
        user_credential.user_id = user.id
        user_credential.account_id = @installed_app.account_id
        user_credential.remote_user_id = remote_user_id
      end
      user_credential.auth_info = params
      user_credential.save!
      user_credential
    end

    def account_id_from_team_id
      remote_map = Integrations::SlackRemoteUser.where(["remote_id = ?",params[:team_id]]).first
      remote_map.account_id if remote_map
    end

    def select_shard_slack(&block)
      @account_id = account_id_from_team_id
      render :json => { :text => "#{t('integrations.slack_v2.message.not_installed')}"} and return unless @account_id
      Sharding.select_shard_of(@account_id) do 
        @current_account = Account.fetch_by_id(@account_id).make_current
        @current_portal = @current_account.main_portal_from_cache.make_current
        yield
      end
    end

    def get_auth_info
      @auth_info ||= begin
        auth_info = @slack_obj.receive('auth_info')
        if auth_info[:error]
          flash[:error] = "#{t('integrations.slack_v2.message.report_error')} : #{auth_info[:error_message]}"
          redirect_path = action == :new ? integrations_applications_path : edit_profile_path(current_user)
          redirect_to redirect_path
        end
        auth_info
      end
    end

    def get_enterprise_id
      team_info = @slack_obj.receive('team_info')
      raise "team info nil" if team_info[:error]
      team_info[:team_info]["enterprise_id"]
    end
end