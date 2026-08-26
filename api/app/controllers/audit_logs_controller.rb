# frozen_string_literal: true

class AuditLogsController < ApiApplicationController
  include DefaultLocaleConcern
  include ReadsToSlave

  skip_before_action :load_object, :before_load_object, :after_load_object
  before_action :transform_type_and_name, only: [:fetch, :export]
  before_action :build_audit_request, only: :fetch
  before_action :set_webhook_url, only: :export
  before_action :validate_export_params, :parse_time, only: :export, unless: :private_api?
  before_action :validate_export_private_api_params, only: :export, if: :private_api?
  before_action :sanitize_export_timestamps, only: :export, if: -> { private_api? && Account.current.er_audit_export_tz_fix? }
  before_action :sanitize_export_params, only: :export
  before_action :validate_user_workspaces, only: [:fetch, :sub_level]

  # Refer: https://confluence.freshworks.com/display/FRES/HyperTrail+Audit+Log+API+Specification
  def fetch
    res = make_fetch_request
    if res
      @response_data = { data: res[:data], next_page_token: res[:next_page_token] }
      render '/response'
    else
      render_service_errors
    end
  end

  def export
    res = make_export_request(params)
    Rails.logger.info "export params #{params.inspect}"
    Rails.logger.debug { "audit export - #{res}" }
    if res && res[:job_id]
      render_success
    else
      render_service_errors
    end
  end

  def sub_level
    context = params[:workspace_display_id].present? ? Workspace.current : current_account
    @response_data = case params[:level]&.to_sym
                     when :group then
                       context.groups_from_cache.collect { |groups| [groups.id, groups.name] }
                     when :sla_policy then
                       params[:workspace_display_id].present? ? context.ws_sla_policies.pluck(:id, :name) : context.sla_policies.pluck(:id, :name)
                     when :change_lifecycle then
                       context.stateflows.where(status: [StateMachine::StateFlow::STATES[:inactive], StateMachine::StateFlow::STATES[:active]]).pluck(:id, :name)
                     when :actor then
                       get_dropdown_values
                     when :agent then
                       get_dropdown_values(true)
                     when :workflows then
                       # This is for flag enabled scenario for fetching event and scheduled workflows
                       get_workflow_ids(context, 'workflows')
                     when :workflow then
                       # This is for flag disabled scenario for fetching workflows. To clean it up on cleaning of er_subflows flag
                       get_workflow_ids(context)
                     when :subflows then
                       # This is for flag enabled scenario for fetching subflows
                       get_workflow_ids(context, 'subflows')
                     when :ola_policy then
                       params[:workspace_display_id].present? ? context.ws_ola_policies.pluck(:id, :name) : context.ola_policies.pluck(:id, :name)
                     when :data_export then
                       get_export_sub_level_options
                     when :credential then
                       params[:workspace_display_id].present? ? context.ws_itil_credentials.pluck(:id, :name) : context.itil_credentials.pluck(:id, :name)
                     when :catalog_item then
                      params[:workspace_display_id].present? ? context.catalog_items.active.pluck(:id, :name) : context.catalog_items.active.pluck(:id, :name)
                     when :document_template then
                      params[:workspace_display_id].present? ? context.document_templates.pluck(:id, :name) : context.document_templates.pluck(:id, :name)
                     when :assignment_policy then
                      context.assignment_policies.pluck(:id, :name)
                     when :journey_name_channel then
                       fetch_journey_dropdown_values
    end

    @response_data ||= []
    render '/response'
  end

  def workflow_log
    @response_data = FreshpipeServices::BaseService.new().from_consumer(:activity_serv, :workflow, {
      object_type: :workflow,
      object_id: params[:workflow_id],
      account_id: Account.current.id,
      since: ((Time.now.utc - 1.year).to_f * 1000).to_i,
      before: (Time.now.utc.to_f * 1000).to_i,
      start_token: params[:start_token]
    })
    render '/response'
  end

  private

  def feature_name
    :audit_log
  end

  def get_workflows_data(association, context)
    workflows = []
    association.select(:id, :name, :parent_id).find_each(batch_size: 100) do |workflow|
      ids = []
      ids << workflow.id
      if workflow.parent_id.present?
        parent_id = workflow.parent_id
        while !parent_id.nil?
          old_parent_id = parent_id
          ids << old_parent_id
          parent_id = (context.presence || account).workflows.select(:parent_id).where(id: parent_id)[0]&.parent_id
          parent_id = nil if old_parent_id == parent_id # If there is any inconsistent data it might cause infinite looping so checked this case.
        end
      end
      workflows << [ids, workflow.name]
    end
    workflows
  end

  def get_workflow_ids(context, type_condition = "")
    if type_condition == 'subflows' && Account.current.er_subflows?
      association = context.all_subflows
    else
      association = context.all_event_workflows
    end
    get_workflows_data(association, context)
  end

  def get_dropdown_values(is_agent_filter = false)
    # is_agent_filter flag added to differentiate performed by and what changed? agent dropdown, because for performed by dropdown we need to send user.id and for agent dropdown we need to send direct id.
    # Since hypertrail supports those respective ids in the respective fields.
    users = []
    if !is_agent_filter
      system_user = current_account.system_user_from_cache
      users.push([system_user.id, system_user.name])
    end
    users.concat(current_account.agents_from_cache.collect { |au| [is_agent_filter ? au.id : au.user.id, au.name] })
    users.concat(current_account.deactivated_agents_from_cache.collect { |au| [is_agent_filter ? au.id : au.user.id, au.user.deactivated_name] })
    users
  end

  def fetch_journey_dropdown_values
    journeys = []

    begin
      statuses = JourneyService::Constants::JOURNEY_STATUSES.join(',')

      # Make the API call using the existing journey service helper
      response = ::Journeys::ApiHelper.perform_api_call(
        :journey_configs,
        { statuses: statuses },
        {},
        :get
      )

      Rails.logger.info("Journey configs API response: #{response}")

      parsed_response = ::Journeys::ApiHelper.render_response_as_json(response)
      journeys = Array.wrap(parsed_response&.dig('response_data', 'journeyConfigs')).map { |j| [j['journey_id'], j['name']] }
      Rails.logger.public_send(journeys.any? ? :info : :warn,
        "Successfully fetched #{journeys.length} journeys from channel API".presence || "No journey configs found in API response"
      )
    rescue => e
      Rails.logger.error("Error fetching journey configs from channel API: #{e.message}")
    end

    journeys
  end

  def get_export_sub_level_options
    sub_level_options = []
    sub_level_options << [DataExport::EXPORT_TYPE[:ticket], I18n.t('admin.workflow.modules.ticket')]
    sub_level_options << [DataExport::EXPORT_TYPE[:agent], I18n.t('module_names.Agent')] if Account.current.er_agent_export_audit_log?
    sub_level_options << [DataExport::EXPORT_TYPE[:contact], MspI18nUtil.i18n('module_names.Requester')] if Account.current.er_req_export_audit_log?
    sub_level_options << [DataExport::EXPORT_TYPE[:ci], I18n.t('header.tabs.asset')]
    sub_level_options << [DataExport::EXPORT_TYPE[:application], I18n.t('user.software')]
    sub_level_options << [DataExport::EXPORT_TYPE[:application_installation], I18n.t('cmdb.items.application_installation')]
    sub_level_options << [DataExport::EXPORT_TYPE[:application_user], I18n.t('cmdb.items.application_user')]
    sub_level_options << [DataExport::EXPORT_TYPE[:asset_installation], I18n.t('cmdb.items.asset_installation')]
    sub_level_options
  end

  def set_webhook_url
    payload = { account_id: current_account.id, current_user_id: current_user.id, exp: 6.hours.from_now.to_i}
    token = HashUtil.jwt_encode(payload)
    params[:webhook_url] = "https://#{current_account.full_domain}#{channel_audit_logs_webhook_path}?token=#{token}"
  end

  def make_fetch_request
    Rails.logger.debug("uri - #{@api.uri}")
    Rails.logger.debug("query_params - #{@api.query_params.inspect}")
    FreshpipeServices::BaseService.new().from_consumer(
      :audit_log_service,
      :generic, { request_uri: @api.uri, query_params: @api.query_params }
    )
  end

  def make_export_request(params)
    FreshpipeServices::BaseService.new().from_consumer_raw(
      :audit_log_service,
      params.merge!({ sub_type: :filtered_export, account_id: Account.current.id })
    )
  end

  def parse_time
    params[:since] = (Time.parse(params[:since]).utc.to_f * 1000).to_i
    params[:before] = (Time.parse(params[:before]).utc.to_f * 1000).to_i
  end

  def sanitize_export_timestamps
    return unless params[:since].present? && params[:before].present?
    params[:since] = params[:since].to_i
    params[:before] = [params[:before].to_i + 999, (Time.now.to_f * 1000).to_i].min
  end

  # eg. http://localhost.freshservice-dev.com:3000/api/_/audit_logs/fetch?action=update&actor=123&type=agent&from_timestamp=121211212121210000&to_timestamp=12121121212121212
  def build_audit_request
    @api = AuditLog::RequestBuilder.new(current_account.id)

    @api.next(params[:next_page_token]) if params[:next_page_token].present?

    if params[:from_timestamp].present? && params[:to_timestamp].present?
      from_ms = params[:from_timestamp].to_i * 1000
      to_ms   = params[:to_timestamp].to_i * 1000
      to_ms += 999 if Account.current.er_audit_export_tz_fix?
      @api.between(from_ms, to_ms)
    end

    if params[:type].present?
      params[:type].split(',').each { |type| @api.filter_by_type(type) }
      @api.filter_by_export_source(params[:source]) if params[:type] == 'data_export' && params[:source].present?
    end

    # using event_action as controller param, as 'action' is reserved by rails
    @api.filter_by_action(params[:event_action]) if params[:event_action].present?

    @api.filter_by_actor(params[:actor]) if params[:actor].present?
    @api.filter_by_name(params[:name]) if params[:name].present?
    @api.filter_by_workspace(params[:workspace_display_id]) if params[:workspace_display_id]
    @api.filter_by_name(['journey_id', params[:journey_id]]) if params[:journey_id].present?
  end

  def render_success
    @response_data = { message: I18n.t('admin.audit_logs.export.success', email: current_user.email) }
    render '/response'
  end

  def validate_export_params
    params[cname].permit(:since, :before, :webhook_url, filters: {})
    audit_log_validation = AuditLogExportValidation.new(params, nil)
    render_custom_errors(audit_log_validation, true) and return unless audit_log_validation.valid?
    audit_log_delegator = AuditLogExportDelegator.new(params)
    render_custom_errors(audit_log_delegator, true) and return unless audit_log_delegator.valid?
  end

  def validate_export_private_api_params
    audit_log_delegator = AuditLogExportPrivateDelegator.new(params)
    render_custom_errors(audit_log_delegator, true) and return unless audit_log_delegator.valid?
  end

  def sanitize_export_params
    workspace_display_id = params.dig('filters', 'workspace_display_id')
    return user_accessible_ws if workspace_display_id.blank? || Array(workspace_display_id).any? { |id| id.to_i == Workspace::WORKSPACE_DISPLAY_ID_ZERO }
    params[cname]['filters']['workspace_display_id'] = params['filters']['workspace_display_id'] = Array(workspace_display_id).map(&:to_s)
  end

  def user_accessible_ws
    params['filters'] ||= {}
    params[cname]['filters'] ||= {}
    params['filters']['workspace_display_id'] = params[cname]['filters']['workspace_display_id'] = User.current.user_workspaces(:manage_audit_logs).map { |ws| ws.display_id.to_s }
  end

  def validate_user_workspaces
    return unless params[:workspace_display_id]
    return if User.current.user_workspaces(:manage_audit_logs).map(&:display_id).include?(params[:workspace_display_id].to_i)
    @response_data = { success: false, message: I18n.t('admin.audit_logs.workspace_validate') }
    render '/response', status: :bad_request
  end

  def transform_type_and_name
    if current_action?('fetch')
      params[:name][0] = 'user_id' if params[:name].present? && params[:name][0]&.eql?('requester_id')
      params[:type] = 'user' if 'requester'.eql?(params[:type])
    else
      transform_type_and_name_for_export
    end
  end

  def transform_type_and_name_for_export
    params[:filters][:type].collect! { |type| fetch_transformed_name(type) } if params.dig(:filters, :type).present?
    params[:audit_log][:filters][:type].collect! { |type| fetch_transformed_name(type) } if params.dig(:audit_log, :filters, :type).present?
    params[:filters][:user_id] = params[:filters].delete(:requester_id) if params.dig(:filters, :requester_id).present?
    params[:audit_log][:filters][:user_id] = params[:audit_log][:filters].delete(:requester_id) if params.dig(:audit_log, :filters, :requester_id).present?
  end

  def fetch_transformed_name(type)
    return (type == 'requester') ? 'user' : type
  end

  def admin_module
    true
  end
end
