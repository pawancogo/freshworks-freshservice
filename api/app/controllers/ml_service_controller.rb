# frozen_string_literal: true

class MlServiceController < ApiApplicationController
  include PredictiveIntelligence::Constants

  skip_around_action :select_shard, only: [:update_freddy_suggestions_multiple, :bulk_onboard, :onboard_kbase_insights, :refresh_cues, :ticket_field_prediction, :tfs_config]
  skip_before_action :build_object, :load_object, :set_current_account, :check_privilege, :verify_authenticity_token,
                     :set_shard_for_payload, :set_client_ip, :check_account_state, :ensure_proper_protocol,
                     :set_time_zone, :check_day_pass_usage_with_user_time_zone, :ensure_proper_fd_domain,
                     :set_cache_buster, :set_locale, only: [:update_freddy_suggestions_multiple, :bulk_onboard, :onboard_kbase_insights, :refresh_cues, :ticket_field_prediction, :tfs_config], raise: false
  before_action :validate_auth, only: [:update_freddy_suggestions_multiple, :bulk_onboard, :onboard_kbase_insights, :refresh_cues, :ticket_field_prediction, :tfs_config]
  before_action :validate_params, only: [:update_freddy_suggestions_multiple, :bulk_onboard, :onboard_kbase_insights, :refresh_cues, :ticket_field_prediction]

  I18N_FIELDS_HASH = Helpdesk::MlTicketFieldSuggester::I18N_TFS_FIELDS

  DEFAULT_THRESHOLD = 'high'

  private_constant :I18N_FIELDS_HASH, :DEFAULT_THRESHOLD

  def update_freddy_suggestions_multiple
    if params[:data].count > 100
      render_request_error(:bad_request, 400)
    else
      save_and_update_predictive_config
      @response_data = @invalid_acc_ids.present? ? {failed_accounts: @invalid_acc_ids} : {status: 'Successfully added configs'}
      render '/response'
    end
  end

  def bulk_onboard
    save_or_update_config
    if @invalid_acc_ids.empty?
      head :ok
    else
      @response_data = {error: 'Invalid fields', accounts: @invalid_acc_ids}
      render '/response', status: 400
    end
  end

  def refresh_cues
    begin
      Sharding.select_shard_of(params[:data][:account_id]) do
        Account.fetch_by_id(params[:data][:account_id]).make_current
        if Account.current.features_included?(:kbase_insights_onboard)
          Account.current.enable_knowledge_cue_refresh!
          SidekiqWorker.enqueue(RefreshKnowledgeCues, { cue_refresh_time: params[:data][:refresh_date] } )
          return head :ok
        end
        head :bad_request, status: 400
      end
    rescue ActiveRecord::RecordNotFound
      head :bad_request, status: 400
    ensure
      Account.reset_current
    end
  end

  def onboard_kbase_insights
    enable_kbase_insights_feature
    @response_data = { invalid_accounts: @invalid_acc_ids }
    render '/response', status: @invalid_acc_ids.present? ? 207 : 200
  end

  def ticket_field_prediction
    acc_id = params['data']['account_id']
    Sharding.select_shard_of(acc_id) do
      Freddy::TicketFieldSuggesterHandler.new(params: params['data']).call
    end
    head :ok
  end

  def tfs_config
    account_id = request.headers['account-id']
    Sharding.select_shard_of(account_id) do
      Account.find(account_id).make_current
      render_data({
        tfs_enabled: Account.current.tfs_enabled?,
        fields: tfs_fields
                  })
    end
  end

  private

  def tfs_fields
    return [] unless Config.ml_tfs_config
    return Config.ml_tfs_config[:fields] if Account.current.mee_tfs_custom_fields?
    # If custom field predictions are not enabled, send only default fields configured
    Config.ml_tfs_config[:fields] & Helpdesk::MlTicketFieldSuggester::I18N_TFS_FIELDS.keys.map(&:to_s)
  end

  def validate_auth
    return if validate_auth_token
    render_request_error(:access_denied, 403)
  end

  def validate_params
    return if params.dig(cname, :data).present?
    render_request_error(:bad_request, 400)
  end

  def save_and_update_predictive_config
    @invalid_acc_ids = []
    params[:data].each do |param_hash|
      acc_id = param_hash['account_id']
      begin
        Sharding.select_shard_of(acc_id) do
          Account.fetch_by_id(acc_id).make_current
          if feature_check(:predictive_intelligence) && (validate_pi_params_field param_hash)
            update_config(param_hash)
            send_predictive_intelligence_email(param_hash)
          else
            @invalid_acc_ids.push(acc_id)
          end
        end
      rescue
        @invalid_acc_ids.push(acc_id)
      end
    end
    Account.reset_current
  end

  def validate_pi_params_field(param_hash)
    param_hash['suggestions_types']&.each do |key, value|
      return false if !(SUGGESTION_TYPE_BY_NAME.key?(key) and 'ADD'.eql?(value))
    end
    return true
  end

  def update_config(param_hash)
    obj = Config.predictive_intelligence_config
    if obj
      param_hash['suggestions_types']&.each do |key, value|
        if 'ADD'.eql?(value)
          obj['ticket_response_suggestion'][key] = {state: true}
        end
      end
      Config.predictive_intelligence = (obj)
    else
      obj = {'ticket_response_suggestion' => {}}
      param_hash['suggestions_types']&.keys&.each do |key|
        obj['ticket_response_suggestion'][key] = {state: true}
      end
      Config.predictive_intelligence = (obj)
    end
  end

  def validate_auth_token
    basic_auth_match = /Basic (.*)/.match(request.authorization)
    return false if basic_auth_match.blank? && basic_auth_match.length < 1
    basic_auth_match[1].eql?(MlServiceConfig[:ml_tfs][:api_token])
  end

  def send_predictive_intelligence_email(param_hash)
    email_keys = []
    param_hash['suggestions_types']&.each do |key, _value|
      email_keys << SUGGESTION_NAME_BY_TYPE[key]
    end
    SidekiqWorker.enqueue(PredictiveIntelligence::PiWorker::SendOnboardMail, {freddy_suggestion: email_keys.to_sentence})
  end

  def save_or_update_config
    @invalid_acc_ids = []
    permitted_params.each do |param_hash|
      acc_id = param_hash['account_id']
      begin
        Sharding.select_shard_of(acc_id) do
          Account.fetch_by_id(acc_id).make_current
          if feature_check(:ml_tfs)
            trained_fields = param_hash['fields'] + (param_hash['custom_fields'] || [])
            # Fetch existing configuration
            tfs_config = Config.ml_tfs&.config || {}
            # Determine if an email should be sent
            send_email = tfs_config[:trained_data].nil?
            # Merge and update the configuration
            Config.ml_tfs = tfs_config.merge(
              fields: tfs_config[:fields] || I18N_FIELDS_HASH.keys.map(&:to_s),
              eligible_fields: tfs_config[:eligible_fields] || I18N_FIELDS_HASH.keys.map(&:to_s),
              threshold: tfs_config[:threshold] || DEFAULT_THRESHOLD,
              enabled: tfs_config.fetch(:enabled, true),
              trained_data: trained_fields
            )
            # Filter and send the email
            email_fields_arr = filter_email_fields_according_to_plan(trained_fields)
            send_tfs_email(Account.current, email_fields_arr) if send_email && email_fields_arr.present?
          else
            @invalid_acc_ids.push(acc_id)
          end
        end
      rescue
        @invalid_acc_ids.push(acc_id)
      end
    end
    Account.reset_current
  end

  def permitted_params
    params[cname].require(:data).map do |param_hash|
      param_hash.permit!  # Allow all unlisted keys to pass through
      param_hash  # Return the modified param_hash
    end
  end

  def filter_email_fields_according_to_plan(fields)
    return [] unless fields
    if(!Account.current.subscription&.valid_predictive_intelligence_forest_plan?)
      array_fields = (fields && fields.kind_of?(Array)) ? fields : []
      return (array_fields - Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN)
    end
    fields
  end

  def enable_kbase_insights_feature
    @invalid_acc_ids = []
    acc_ids = params[cname].dig(:data, :account_ids)
    acc_ids.each do |acc_id|
      begin
        Sharding.select_shard_of(acc_id) do
          Account.fetch_by_id(acc_id).make_current
          if Account.current.kbase_insights_enabled?
            Account.current.features.kbase_insights_onboard.create
            Solution::KnowledgeCue::KbaseInsightsOnboarder.new(freddy_config:{}).seed_kbase_insights_ticket_source
          else
            @invalid_acc_ids.push(acc_id)
          end
        end
      rescue => e
        @invalid_acc_ids.push(acc_id)
        Rails.logger.error "Account ID - #{acc_id} Not Present -> #{e.message}"
        NewRelic::Agent.notice_error(e, { error_desc: "Error occured while creating kbase insights data for account id - #{acc_id}" })
      ensure
        Account.reset_current
      end
    end
  end
  def send_tfs_email(account, fields)
    SidekiqWorker.enqueue(
      Ml::TicketFieldSuggester::SendEligibilityEmail,
      fields: Account.current.mee_tfs_v2_ui_erm? ? [] : fields.map { |field| I18n.t(I18N_FIELDS_HASH[field.to_sym]) }
      )
  end

  def feature_check(feature)
    Account.current.features_included?(feature)
  end
end
