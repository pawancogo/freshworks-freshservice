# frozen_string_literal: true

class Ticket::TicketFieldSuggesterController < Ticket::ApplicationController
  include DefaultLocaleConcern
  include PredictiveIntelligence::Freddy
  include GlobalOnlyModuleValidationConcern

  skip_before_action :build_object, :load_object

  skip_before_action :set_current_account, :check_privilege, :verify_authenticity_token,
                     :set_shard_for_payload, :set_client_ip, :check_account_state, :ensure_proper_protocol,
                     :set_time_zone, :check_day_pass_usage_with_user_time_zone, :ensure_proper_fd_domain,
                     :set_cache_buster, :set_locale, only: [:enable]
  before_action :validate_change_status_params, only: :change_field_status
  before_action(only: [:fetch_accuracy_for_all_confidence_thresholds, :update_confidence_for_field]) do |c|
    c.requires_feature :ml_tfs
  end

  def toggle
    Config.ml_tfs_config[:enabled] = !current_account.tfs_enabled?
    Config.ml_tfs = Config.ml_tfs_config
    @response_data = { msg: (I18n.t(Config.ml_tfs_config[:enabled] ? "admin.ticket_field_suggester.activate" : "admin.ticket_field_suggester.deactivate")), status: Config.ml_tfs_config[:enabled] }
    render "/response"
  end

  def enable
    acc = HashUtil.jwt_decode(params[:token])
    Account.fetch_by_id(acc[:account_id]).make_current
    Config.ml_tfs_config[:enabled] = true
    Config.ml_tfs = Config.ml_tfs_config
    redirect_to "/a/admin/ticket_field_suggester"
  rescue => e
    render_request_error(:bad_request, 400)
  ensure
    Account.reset_current
  end

  def save
    ml_hash = Config.ml_tfs_config
    # @fields_arr was set using the params. That is why it is failing.
    ml_hash[:fields] = params[cname]["fields"]
    success_save = Config.ml_tfs=(ml_hash)
    status = success_save ? I18n.t("admin.ticket_field_suggester.status.success") : I18n.t("admin.ticket_field_suggester.status.error")
    @response_data = {status: status}
    render "/response"
  end

  def change_field_status
    head :bad_request and return unless Config.ml_tfs_config[:enabled]
    return unless Config.ml_tfs = Config.ml_tfs_config.merge(fields: fields_to_enable)

    push_tfs_field_update_event if current_account.tfs_unification?
    render_data({status: I18n.t("admin.ticket_field_suggester.status.success")})
  end

  def fetch_fields
    config = ml_tfs_config
    all_fields_insights_raw = fetch_accuracy_for_all_fields
    all_fields_insights = all_fields_insights_raw ? JSON.parse(fetch_accuracy_for_all_fields) : {}
    Rails.logger.info("all_fields_insights are #{all_fields_insights.inspect}")
    Rails.logger.info("config are #{config.inspect}")
    Rails.logger.info("fields are #{fields.inspect}")
    Rails.logger.info("eligible_fields are #{eligible_fields.inspect}")
    @response_data = {
        tfs_enabled: current_account.tfs_enabled? ,
        fields: get_translated_field_array_for_view(fields, eligible_fields, all_fields_insights)
    }
    @response_data[:custom_fields_limit] = custom_fields_limit if Account.current.mee_tfs_custom_fields?
    render "/response"
  end

  def toggle_for_ticket
    ticket = Helpdesk::Ticket.find_by_param(params[:display_id], current_account)
    ticket_hash = ticket.ml_tfs_attributes
    if ticket_hash.key?(:toggle_prediction)
      ticket_hash.delete(:toggle_prediction)
    else
      ticket_hash[:toggle_prediction] = params[:state]
    end
    ticket.schema_less_ticket.update_columns(text_tc04: ticket.ml_tfs_attributes)
    head :ok
  end

  def fetch_accuracy_for_all_confidence_thresholds
    begin
      data_params = { field: params["field"] }
      @response_data = JSON.parse(send_ml_request(:insight_inspector_silder_tweak_api, data_params))
      render "/response"
    rescue => err
      NewRelic::Agent.notice_error(err, account_id: current_account.id)
      render_request_error(:internal_error, 500)
    end
  end

  def update_confidence_for_field
    begin
      data_params = {
        fieldname: cname_params["field"],
        updated_confidence: cname_params["confidence"]
      }
      send_ml_request(:insight_feedback_api, data_params)
      @response_data = {
       success: true
      }
      render "/response", status: 200
    rescue => err
      NewRelic::Agent.notice_error(err, account_id: current_account.id)
      render_request_error(:internal_error, 500)
    end
  end

  private

  def admin_module
    true
  end

  def get_translated_field_array_for_view(fields, eligible_fields, all_fields_insights)
    return [] if !eligible_fields.present?
    fields = [] if !fields.present?
    eligible_fields.each_with_object([]) do |field_for_view, fields_array|
      field_status_hash = get_field_status_with_message(field_for_view.to_sym)
      fields_array << {
          id: field_for_view,
          name: all_fields_by_name[field_for_view].translated_label_in_portal, # TODO: update this line to get Name for a custom field
          checked: fields.include?(field_for_view) ? true : false,
          disabled: field_status_hash[:disabled],
          message:  field_status_hash[:message], # TODO: update below code to get label for custom field
          label: all_fields_by_name[field_for_view].translated_label_in_portal,
          default_field: all_fields_by_name[field_for_view].default?,
          training_status: training_status(field_for_view.to_sym)
      }
      fields_array.last.merge!(all_fields_insights[field_for_view]) if all_fields_insights[field_for_view]
      fields_array
    end

  end

  def get_field_status_with_message(field)
    field_status_hash = {}
    field_status_hash[:disabled] = false
    field_status_hash[:message] = ""
    if(:priority == field && current_account.priority_matrix_feature_enabled? && current_account&.priority_matrix&.enabled?)
      field_status_hash[:disabled] = true
      field_status_hash[:message] = I18n.t("ticket_field_suggestor.tool_tip.#{field}.priority_enabled")
    elsif :impact == field && current_account.auto_ticket_impact_switch_enabled?
      field_status_hash[:message] = I18n.t("ticket_field_suggestor.tool_tip.#{field}.auto_ticket_impact_switch_enabled")
    end
    field_status_hash
  end

  def training_status(field)
    # Define a map of training issues to statuses
    training_status_map = {
      nil => 'completed',
      'insufficient_data' => 'in_progress',
      'partially_insufficient_data' => 'in_progress',
      'misc_error' => 'in_progress',
      'high_dropdown_values' => 'failed'
    }

    # Check if the TFS V2 flag is enabled
    if Account.current.mee_tfs_v2_erm?
      # Logic for TFS V2 enabled
      trained_data = Config.ml_tfs_config[:trained_data] || []
      field_result = trained_data.find do |data|
        data.is_a?(Hash) && data[:name] == field.to_s
      end

      return nil if field_result.blank? # Return nil if no matching field_result

      training_status_map[field_result[:training_issue]] # Determine the status based on training issue
    else
      # Logic for TFS V2 not enabled
      'completed' if Config.ml_tfs_config[:fields].include?(field.to_s)
    end
  end

  def validate_change_status_params
    params.require(cname).permit(:field, :custom_field, :checked)
    return if all_fields_by_name[params[:field] || params[:custom_field]]
    @response_data = { status: I18n.t('admin.ticket_field_suggester.invalid_params') }
    render '/response', status: :bad_request
  end

  def ml_tfs_config
    @ml_tfs_config ||= Config.ml_tfs_config
  end

  def filter_field_according_to_plan(config)
    return [], [] unless config

    fields_array = get_array(config[:fields])

    if predictive_intelligence_forest_plan?
      [fields_array, ml_tfs_eligible_fields_array]
    else
      forest_plan_fields = Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN
      [fields_array - forest_plan_fields, ml_tfs_eligible_fields_array - forest_plan_fields]
    end
  end

  private

  def all_fields_by_name
    @all_fields_by_name ||= begin
      ticket_fields = default_eligible_fields.index_by(&:tfs_field_name)
      custom_fields = eligible_custom_dropdown_and_nested_fields.index_by(&:tfs_field_name)
      default_nested_fields = eligbile_default_nested_fields.index_by(&:name)
      ticket_fields.merge(custom_fields).merge(default_nested_fields).with_indifferent_access
    end
  end

  def eligbile_default_nested_fields
    account.nested_ticket_fields
          .joins(:ticket_field)
          .where(ticket_field: { default: true })
  end
  def default_eligible_fields
    if Account.current.tfs_unification?
      account.ticket_fields.where(name: Freddy::CopilotConstants::TFS_DEFAULT_FIELD_NAMES)
    else
      default_eligble_field_names = %i(group category sub_category item_category urgency priority impact)
      account.ticket_fields.where(name: default_eligble_field_names)
    end
  end

  def fields_to_enable
    current_fields = Config.ml_tfs_config[:fields] || []
    field = all_fields_by_name[params[:field] || params[:custom_field]]
    field_names = Account.current.mee_tfs_v2_ui_erm? ? [field.tfs_field_name] + field.nested_fields.map(&:tfs_field_name) : [field.tfs_field_name]
    params[:checked] ? current_fields | field_names : current_fields - field_names
  end

  def ml_tfs_eligible_fields_array
    default_eligible_fields.map(&:tfs_field_name) + eligbile_default_nested_fields.map(&:name) + eligible_custom_dropdown_and_nested_fields.map(&:tfs_field_name)
  end

  def eligible_custom_dropdown_and_nested_fields
    return [] unless current_account.mee_tfs_custom_fields?
    if Account.current.multi_workspace_mode?
      global_workspace_custom_dropdown_and_nested_fields
    else
      primary_workspace_custom_dropdown_and_nested_fields
    end
  end

  def global_workspace_custom_dropdown_and_nested_fields
    Account.current.global_workspace_from_cache.all_ticket_fields_from_cache
    .select { |field| %w[custom_dropdown nested_field].include?(field.field_type) }
    .reject { |field| field.field_options["section"] }
  end

  def primary_workspace_custom_dropdown_and_nested_fields
    Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID].all_ticket_fields_from_cache
    .select { |field| %w[custom_dropdown nested_field].include?(field.field_type) }
    .reject { |field| field.field_options["section"] }
  end

  def predictive_intelligence_forest_plan?
    current_account.subscription.valid_predictive_intelligence_forest_plan?
  end

  def fetch_accuracy_for_all_fields
    begin
      send_ml_request(:all_fields_insights_api)
    rescue => err
      NewRelic::Agent.notice_error(err, account_id: current_account.id)
    end
  end

  def send_ml_request(url, data_params = {})
    data = { account_id: Account.current.id.to_s }
    data.merge!(data_params)
    request_url = MlServiceConfig[:ml_tfs][url]
    headers = { "Content-Type" => MlServiceConfig[:ml_tfs][:content_type], 'authorization' => "Bearer #{freddy_jwt_token(Account.current.id)}" }
    api_client = ServiceHelpers::ServiceClient.new(headers, data.to_json, :post, request_url, :ml_tfs)
    api_client.make_request
  end

  def get_array(object)
    (object && object.kind_of?(Array)) ? object : []
  end

  def custom_fields_limit
    MemoizeUntil.day(:tfs_custom_field_limit) do
      BaseRedis.get_key(Redis::RedisKeys::TFS_CUSTOM_FIELD_LIMIT).to_i
    end
  end

  def push_tfs_field_update_event
    field = all_fields_by_name[params[:field] || params[:custom_field]]
    return unless field

    Freddy::Central::TicketFieldSuggesterHelper.new.push_tfs_field_update_event(
      id: field.id,
      name: field.name,
      field_type: field.field_type,
      enabled: params[:checked],
      nested_fields: field.try(:nested_ticket_fields)&.presence
    )
  end
end
