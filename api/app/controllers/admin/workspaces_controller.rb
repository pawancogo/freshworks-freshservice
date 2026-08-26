# frozen_string_literal: false
class Admin::WorkspacesController < ApiApplicationController
  include AgentsHelper
  include WorkspaceHelper
  include GettingStarted::AccountOnboardingConcern
  include ExportCsvUtil
  include ExportHelper
  include DefaultLocaleConcern

  before_action :validate_ws_params, only: [:create, :update, :destroy]
  before_action :check_restricted_privilege, only: [:update, :convert_to_non_restricted, :agent_groups]
  before_action :validate_archival_request, only: [:update , :destroy]
  before_action :validate_ws_privilege, only: [:create]
  before_action :validate_org_ws_access, only: [:organize_workspace]
  before_action :assign_workspace_logo, only: [:create, :update]
  before_action_for_account :mark_support_portal_for_reset, only: [:update, :destroy], mode: :msp
  before_action :validate_user_limit, only: [:create]
  before_action :validate_ticket_type, only: [:create]
  before_action :validate_ws_agent, only: [:update, :destroy, :convert_to_restricted, :convert_to_non_restricted]
  after_action :publish_workspace_data, only: [:update]
  before_action_for_account :validate_edit_allowed, mode: :msp, only: [:update, :destroy]

  skip_before_action :validate_params, only: [:convert_to_restricted, :convert_to_non_restricted, :signup]
  after_action :getting_started_session, only: [:signup]
  before_action :can_access_workspace_meta, only: [:meta]
  before_action :can_access_workspace_agents, only: [:agents]
  before_action :sanitize_params_for_index, only: [:index, :export]
  before_action :load_objects, only: %i[index meta]
  skip_before_action :load_object, only: [:meta, :organize_workspace, :remove_section,  :signup, :risk_threshold, :update_risk_threshold]
  skip_before_action :check_privilege, only: [:meta, :organize_workspace, :remove_section,  :signup]
  before_action :load_visible_include_global_object, only: [:risk_threshold, :update_risk_threshold]
  skip_before_action :redirect_to_workspace_selection, only: [:signup]
  before_action :set_locale, only: [:meta, :configure_export]
  before_action :validate_notification_update_params, only: [:update_notifications_preference]
  before_action :make_current, only: [:update_notifications_preference, :portal_template_preference]
  after_action :save_onboarding_progress, only: [:create], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service
  before_action :load_adjacent_workspaces, :verify_adjacent_workspace_id, only: [:adjacent_workspaces]
  before_action :validate_risk_threshold_params, only: [:update_risk_threshold]

  def show
    render_blueprint(WorkspaceBlueprint, @item, { view: fetch_view, root: :workspace, include_support_portals: true })
  end

  def index
    include_ws_managers = params[:include_managers].to_s.to_bool
    options = { view: fetch_view, root: 'workspaces', include_managers: include_ws_managers, include_support_portals: params[:include_support_portals].to_s.to_bool, context: 'list'  }
    options[:meta] = @meta_info.dig(:meta) if Current.private_api?
    if @items == :fallback && !Current.private_api?
      # For public API filtering, we should return failure if something went wrong with fetching records for the given filter.
      # We don't render the default records from the DB on failure.
      render_request_error(:internal_error, 500)
    else
      ActiveRecord::Associations::Preloader.new(records: Array(@items), associations: [{ managers: { agent: :user} }]).call if include_ws_managers
      render_blueprint(WorkspaceBlueprint, @items, options, :ok)
    end
  end

  def meta
    @json_response = { templates: default_templates, account_admins: account_admins,
                       business_function: Account.current.esm_cloud_type? ? Group::NON_IT_BUSINESS_FUNCTION_VALUES : Group::BUSINESS_FUNCTION_VALUES,
                       business_agent_addon: Account.current.business_agent_type_addon?,
                       workspace_interaction_data: workspace_interaction_data,
                       available_licenses: { business_licenses: available_business_agent_licenses, technical_licenses: available_agents, day_passes: available_passes },
                       global_workspace_id: Account.current.global_workspace_from_cache.display_id }
    exclude_templates = [:global, :all_purpose, :blank_template]
    exclude_templates << :it if Account.current.esm_cloud_type?
    @json_response[:unselected_workspaces] = @items.present? ? Workspace::TEMPLATE_TYPE.except(*@items.map(&:template_type_name).map(&:to_sym).push(exclude_templates).flatten).keys.map(&:to_s) : []
    @json_response = @json_response.to_json
    render '/json_response', status: :ok
  end

  def organize_workspace
    @json_response = {}
    ow_enable_tracker = Itil::RedisKeys::ORGANIZE_WORKSPACE_ENABLE_TRACKER % { account_id: Account.current.id }
    tracker_status = BaseRedis.get_key(ow_enable_tracker)&.to_sym
    if Account.current.ws_configs_migration? && Account.current.cloned_instance.present? && Account.current.cloned_instance.completed?
      BaseRedis.del(ow_enable_tracker)
      tracker_status = :completed
    elsif tracker_status.blank?
      tracker_status = :enqueued
      SidekiqWorker.enqueue(OrganizeWorkspace::Enabler, {})
      BaseRedis.set_key(ow_enable_tracker, tracker_status)
    end
    @json_response[:organize_workspace_status] = tracker_status.to_s
    @json_response = @json_response.to_json
    render '/json_response', status: :ok
  end

  def agents
    @workspace_agents = @item.agents_from_cache
    head :no_content and return if @workspace_agents.blank?
    @json_response = { agents: agent_info_json(@item) }
    @json_response = @json_response.to_json
    render '/json_response', status: :ok
  end

  def create
    assign_protected
    @item.primary = false
    @item.seed_data = true
    @item.seed_template_data = @meta[:seed_data] && (params[cname]['template_type'] != Workspace::TEMPLATE_TYPE[:blank_template])
    @item.selected_request_type = @meta[:ticket_type]
    render_custom_errors(@item) and return unless @item.save
    get_workspace_service.post_save_actions(@item, params)
    render_blueprint(WorkspaceBlueprint, @item, { view: fetch_view }, 201)
  end

  def update
    # using params_hash to emsure preferences gets saved as InDifferentAccessHash as in production in r4
    if archived?
      process_archival
    else
      process_update
    end
  rescue Exception => e
    Rails.logger.error "Error while updating Workspace #{@item.inspect}, #{e.message} : #{e.backtrace}"
    NewRelic::Agent.notice_error(e, {args: @item.inspect, error_msg: e.message})
    render_custom_errors(@item)
  end

  def destroy
    if @item.update(state: Workspace::WORKSPACE_STATE[:archived])
      head :no_content
    else
      render_custom_errors(@item)
    end
  end

  def process_update
    render_request_error(:cannot_convert_to_non_restricted, 400) and return if @item.approval_module_mappings.requested.present? && params[cname].key?(:restricted)
    render_custom_errors(@item) and return unless @item.update(params_hash(params[cname]))
    render_blueprint(WorkspaceBlueprint, @item, { view: fetch_view })
  end

  def process_archival
    render_request_error(:duplicate_archival_request, 400) and return if @item.approval_module_mappings.requested.present?
    return initiate_approval if non_ws_manager_in_res_ws
    process_update
  end

  def initiate_approval
    result = Workspaces::WorkspaceApprovalService.initiate_approval(workspace: @item)
    @response_data = result[:data]
    if result[:success]
      render '/response'
    else
      render_custom_errors(@item)
    end
  end

  def approval_reminder
    result = Workspaces::WorkspaceApprovalService.send_reminder(workspace: @item)
    @response_data = result[:data]
    render '/response'
  end

  def approval_cancel
    result = Workspaces::WorkspaceApprovalService.cancel_approval(workspace: @item)
    @response_data = result[:data]
    if result[:success]
      render '/response'
    else
      render_custom_errors(@item)
    end
  end

  def publish_workspace_data
    return unless @meta && (@meta[:publish_service_items] || @meta[:publish_solution_articles])
    SidekiqWorker.enqueue(PublishWorkspaceData, { current_account_id:  Account.current.id, workspace_id: @item.display_id, user_id: User.current.id,
                                                  publish_service_items: @meta[:publish_service_items], publish_solution_articles: @meta[:publish_solution_articles] })
  end

  def remove_section
    # TODO: currently its implemented in a way, when remove section clicked its removed for all users as per given requirements, need to discuss with PM whether we need to this in user context.
    additional_settings = current_account.account_additional_settings_from_cache.additional_settings.merge({workspace_remove_quickadd: true})
    @json_response = { remove_templates: current_account.account_additional_settings.update({ additional_settings: additional_settings }) }
    @json_response = @json_response.deep_stringify_keys!.to_json
    render '/json_response', status: :ok
  end

  def convert_to_restricted
    render_request_error(:workspace_admins_required, 400) and return if params[:user_ids].blank?
    render_custom_errors(@item) and return unless @item.update(restricted: true)
    associate_workspace_admins(@item, params)
    render_blueprint(WorkspaceBlueprint, @item, {view: :private_api, root: :workspace})
  end

  def convert_to_non_restricted
    render_request_error(:cannot_convert_to_non_restricted, 400) and return if @item.approval_module_mappings.requested.present?
    render_custom_errors(@item) and return unless @item.update(restricted: false)
    render_blueprint(WorkspaceBlueprint, @item, {view: :private_api, root: :workspace})
  end

  def agent_groups
    load_object
    @json_response = GroupBlueprint.render(@item.groups, view: :dropdown)
    render '/json_response', status: :ok
  end

  def signup
    # example payload POST API
    # {"cloud_type": { "name": "ITSM/ESM", "template_type": "it", msp: false}, "skip": true/false }
    begin
      success = false
      if workspace_setup_pending? # esm_cloud_type? check handled inside.
        AccountSignup::Executor.new(params: params[cname]).execute
        success = true
      end
      @json_response = { success: success }
      render '/response', status: success ? :ok : :bad_request
    rescue Exception => e
      Rails.logger.error "Error while signup workspace call  #{current_account.inspect}, #{e.message} : #{e.backtrace}"
      NewRelic::Agent.notice_error(e, {args: params.inspect, error_msg: e.message})
      render_errors([])
    end
  end

  def update_notifications_preference
    manage_workspace_notification_preferences @item, params[:override]
    @response_data = { success: true }
    render '/response'
  end

  def portal_template_preference
    portal = Portal::FinderService.new.get_portal(@item.portal_id)
    render_blueprint(PortalBlueprint, portal, {view: :template_preference})
  end

  def load_adjacent_workspaces
    @previous_workspace = find_adjacent('DESC')
    @next_workspace = find_adjacent('ASC')
  end

  def adjacent_workspaces
    @json_response = { previous_workspace: @previous_workspace, next_workspace: @next_workspace }.to_json
    render '/json_response', status: :ok
  end

  def risk_threshold
    render_blueprint(WorkspaceBlueprint, @item, { view: :risk_threshold })
  end

  def update_risk_threshold
    if update_risk_threshold_preferences(@item, params)
      render_blueprint(WorkspaceBlueprint, @item, { view: :risk_threshold })
    else
      render_custom_errors(@item)
    end
  end

  def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end

  def configure_export
    @json_response = { export_fields: export_workspace_fields }.to_json
    render '/json_response', status: :ok
  end

  def export
    allowed_fields = export_workspace_fields.map { |ewf| ewf[:value] }
    permit_export_params(params[cname], allowed_fields)
    additional_options = { user: current_user.id, client_ip: Thread.current[:client_ip] }
    @json_response = export_common(params, ExportWorkspace, additional_options)
    render '/json_response', status: :accepted
  end

  private

  def can_access_workspace_meta
    has_manage_ws_privilege = current_user.user_workspaces(:manage_workspace).present?
    has_view_admin_privilege = current_user.privilege?(:view_admin) && (current_user.user_workspaces_exclude_global(:view_admin).count > 1)
    render_request_error(:access_denied, 403) unless has_manage_ws_privilege || has_view_admin_privilege
  end

  def can_access_workspace_agents
    privileges = [:view_agents, :manage_ci, :admin_tasks]
    has_access = privileges.any? do |priv|
      if priv == :admin_tasks || priv == :view_agents
        current_user.privilege?(priv, nil, options: { account_level_access: true }) || current_user.privilege?(priv, nil, options: { workspace_id: @item.display_id })
      else
        current_user.privilege?(priv, nil, options: { workspace_id: @item.display_id })
      end
    end
    render_request_error(:access_denied, 403) unless has_access
  end

  def validate_notification_update_params
    render_request_error(:bad_request, 400) if ![true, false].include?(params.dig(:override)) || @item.global_workspace?
  end

  def scoper
    get_workspace_service.scoper
  end

  def default_templates(templates = {})
    workspace_templates = Account.current.esm_cloud_type? ? Workspace::TEMPLATE_TYPE.except(:global, :it) : Workspace::TEMPLATE_TYPE.except(:global)
    workspace_templates.map { |k, _v| templates[k] = { name: I18n.t("js_translations.workspace.templates.#{k}.name"), description: Workspace.fetch_description(k)} }
    templates.deep_stringify_keys!
  end

  def validate_ticket_type
    return if @item.it_like_template?

    render_request_error(:business_workspace_invalid_ticket_type, 400) if @meta[:ticket_type].present? && TicketConstants.business_sr_type_names.keys.exclude?(@meta[:ticket_type])
  end

  def load_object
    @item = scoper.visible.find_by(display_id: params[:id])
    log_and_render_404 and return if @item.blank?
  end

  def load_visible_include_global_object
    @item = scoper.visible_include_global.find_by(display_id: params[:id])
    log_and_render_404 and return if @item.blank?
  end

  def load_objects
    if Current.private_api? && params[:es_search].to_s == 'true' || es_supported_for_public_api?
      @items = fetch_items_from_es
      # If ES search fails for some reason for public API calls with query, we should not return the fallback default records from the DB.
      # Instead, we should return an error response.
      return if @items == :fallback && es_supported_for_public_api? && params[:query].present?
      return unless @items == :fallback
    end
      visible_workspaces = scoper.default_visibility
      @items = visible_workspaces.paginate(page: page, per_page: per_page)
      @meta_info ||= {} # Initialize @meta_info if it's nil
      @meta_info[:meta] = ListMetaBuilder.new(@items).as_json
      @meta_info[:meta][:source] = Workspace::FALLBACK_SOURCE
  end

  def render_blueprint(blueprint, data, options = {}, status = 200, location = nil)
    @json_response = blueprint.render(data, options)
    render '/json_response', status: status, location: location
  end

  def validate_params
    before_validation
    workspace = get_workspace_service.validator.new(params[cname], params[:action], @item, string_request_params?)
    render_custom_errors(workspace, true) and return unless workspace.valid?
  end

  def before_validation(state = params[cname][:state], template_type = params[cname][:template_type])
    params[cname] = get_workspace_service.transform_before_validation(params[cname], params[:action])
    entity = get_workspace_service.entity
      params[cname][:state] = resolve_state(state, entity) if state.present?
      params[cname][:template_type] = entity::TEMPLATE_TYPE[template_type.to_sym] if template_type.present?
  end

  def assign_workspace_logo
    return unless params[cname].key?(:workspace_logo)

    if params[cname][:workspace_logo].blank?
      @item.workspace_logo.destroy if !@item.new_record?
    else
      logo_params = params[cname][:workspace_logo]
      logo_params['content_file_name'] = logo_params['content_file_name'].strip().gsub(/\s/, '_')
      params[cname][:workspace_logo] = @item.build_workspace_logo(description: 'workspace_logo', content: logo_params[:content], content_content_type: logo_params[:content_content_type],
                                        content_file_size: logo_params[:content_file_size], content_file_name: logo_params[:content_file_name])
      @item.send(:attribute_will_change!, :workspace_logo)
    end
  end

  def mark_support_portal_for_reset
    return unless archived? || params[cname].key?(:support_portal_id) && params[cname][:support_portal_id].blank?
    @item.set_support_portal_id_to_nil = true
  end

  def archived?
    params[:action].eql?('destroy') || params[cname][:state].eql?(Workspace::WORKSPACE_STATE[:archived])
  end

  def non_ws_manager_in_res_ws
    return false unless @item.restricted
    return false unless current_user.play_god_admin?
    workspace_privilege = WorkspacePrivilege.find_by(workspace_id: @item.display_id, user_id: current_user.id)
    return false if workspace_privilege&.manager?
    true
  end

  def archive_ws_sandbox(workspace_id)
    return unless archived? || Account.current.has_sandbox?
    sandbox_account_id = Account.current.sandbox_account_id
    prod_account = Account.current
    Sharding.select_sandbox_shard do
      sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
      ActsAsTenant.current_tenant = sandbox_account
      sandbox_ws = sandbox_account.workspaces.find_by(display_id: @item.display_id)
      if sandbox_ws.present?
        sandbox_ws.make_current
        sandbox_ws.update(params[cname]) if params[cname].present?
      end
    end
    prod_account.make_current
    ActsAsTenant.current_tenant = prod_account
  end

  def assign_protected
    @item.state = params[:workspace][:state] if params[:workspace][:state].present?
    @item.template_type = params[:workspace][:template_type] if params[:workspace][:template_type].present?
  end

  def permit_params
    params_to_permit = get_workspace_service.entity::PERMITTED_PARAMS
    params_to_permit |= ParamsHelper.hash_like?(params[cname][:workspace_logo]) ? Workspace::WORKSPACE_LOGO_HASH : Workspace::WORKSPACE_LOGO
    params[cname] = params[cname].permit(*params_to_permit)
  end

  def workspace_interaction_data
    { remove_templates: Account.current.account_additional_settings_from_cache.additional_settings.dig(:workspace_remove_quickadd) || false,
      workspace_max_display_id: Workspace&.maximum(:display_id).to_i
    }
  end

  def sanitize_params
    params[:user_ids] = Account.current.users.where(id: params[:user_ids]).ids
    @meta = params.delete(:meta) || {}
    params[cname] = get_workspace_service.transform_params(params[cname], params[:action], @item)
  end

  def build_object
    # assign already loaded account object so that it will not be queried repeatedly in model
    account_included = scoper.attribute_names.include?('account_id')
    build_params = account_included ? { account: current_account } : {}
    # using params_hash to emsure preferences gets saved as InDifferentAccessHash as in production in r4
    @item = scoper.new(build_params.merge(params_hash(params[cname]).except(:workspace_logo)))
    # assign account separately if it is protected_attribute.
    @item.account = current_account if account_included
  end

  def account_admins
    admins = Account.current.admin_task_agents
    return {} if admins.blank?
    admins.map { |user| [user.id, { email: user.email, name: user.name } ] }.to_h
  end

  def validate_ws_params
    generate_validation_error("#{fetch_prop}_destroy") and return unless ws_deletion_allowed?
    generate_validation_error("#{fetch_prop}_create") and return unless ws_creation_allowed?
    generate_validation_error("#{fetch_prop}_publish") and return unless ws_publish_allowed?
    generate_validation_error("#{fetch_prop}_ws_restriction") and return unless ws_restriction_allowed?
    render_request_error(:bad_request, 400) and return if params[cname]&.dig(:workspace_logo, :content) =~ AttachmentsController::HTTP_REGEXP
  end

  def ws_deletion_allowed?
    return true unless params[:action] == 'destroy' || (params[:action] == 'update' && params[cname][:state].eql?(Workspace::WORKSPACE_STATE[:archived]))
    return false if current_user.business_agent?
    @item.deletable_workspace?
  end

  def ws_creation_allowed?
    return true unless params[:action] == 'create' && (current_account.has_sandbox? || current_account.is_sandbox?)
    return false if current_account.is_sandbox?
    Workspace.multi_workspace_mode?
  end

  def ws_publish_allowed?
    return true unless params[:action] == 'update' && params[cname][:state].eql?(Workspace::WORKSPACE_STATE[:active])
    @item.publishable_workspace?
  end

  def ws_restriction_allowed?
    return true unless params[:action] == 'update' && params[cname].key?(:restricted)
    @item.publishable_workspace?
  end

  def generate_validation_error(message)
    render_errors({message: I18n.t("js_translations.workspace.sandbox.#{message}")}, {code: 'operation_not_allowed'})
  end

  def fetch_prop
    return 'sb' if current_account.is_sandbox?
    'prod' if current_account.has_sandbox?
  end

  def agent_info_json(workspace)
    json_array = []
    user_ids = @workspace_agents.map(&:user_id)
    workspace_leaders = WorkspacePrivilege
                          .where(workspace_id: workspace.display_id, user_id: user_ids)
                          .pluck(:user_id, :leader)
                          .to_h

    @workspace_agents.each do |agent|
      json_array << { id: agent.user_id, first_name: agent.first_name,
                   last_name: agent.last_name, email: agent.email, occasional: agent.occasional,
                   avatar: agent.user.avatar_url_with_expiry(:original, nil, 7.days.to_i),
                   admin: agent.user.workspace_admin?(workspace), license_type: agent.license_type,
                   workspace_manager: workspace_leaders[agent.user_id].to_s.to_bool}
      json_array.last[:agent_id] = agent.id if channel_api?
    end
    json_array
  end

  def getting_started_session
    session[:onboard_user] = true
  end

  def check_restricted_privilege
    # Check this only for restricted workspace updates
    return unless @item.restricted

    manage_ws = current_user.privilege?(:manage_workspace, nil, options: { workspace_id: @item.display_id })
    has_access = if archived?
      WorkspaceStrategies::Helpers::Workspace.fetch('can_manage_workspace?') || manage_ws
    else
      manage_ws
    end
    render_request_error(:access_denied, 403) unless has_access
  end

  def validate_org_ws_access
    return if Account.current.organize_workspace? || Account.current.ws_configs_migration?
    render_request_error(:access_denied, 403)
  end

  def fetch_view
    get_workspace_service.fetch_view
  end

  def validate_ws_agent
    user_ids = Account.current.workspace_admins([@item.display_id]).map(&:id)
    if :convert_to_non_restricted.eql?(action)
      leader_access = User.current.privilege?(:manage_workspace, nil, options: { restricted_leader_access: true, workspace_id: @item.display_id })
      check_ws_privilege(user_ids, leader_access)
    else
      manage_user_access = User.current.privilege?(:manage_workspace, nil, options: { workspace_id: @item.display_id }) # account wide permissions
      check_workspace_without_agent if :convert_to_restricted.eql?(action)
      return if archived? && current_user.play_god_admin?
      check_ws_privilege(user_ids, manage_user_access)
    end
  end

  def check_workspace_without_agent
    render_request_error(:workspace_without_agent, 400) if @item.agent_ids.empty?
  end

  def validate_archival_request
    validate_ws_privilege if archived?
  end

  def validate_ws_privilege
    return true if WorkspaceStrategies::Helpers::Workspace.fetch('can_manage_workspace?')

    render_request_error(:access_denied, 403)
  end

  def check_ws_privilege(user_ids, access)
    # Check for restricted workspace updates and workspace updates
    render_request_error(:agent_without_ws_access, 403) and return if !user_ids.include?(User.current.id) && !access
  end

  def get_workspace_service
    @service ||= WorkspaceService::Manager.get_service
  end

  def validate_filter_params(additional_fields = [])
    super(get_workspace_service.entity::DEFAULT_INDEX_FIELDS)
    return unless es_supported_for_public_api? && params[:query].present?
    parsed_params = JSON.parse(params[:query].strip)
    render_errors(query: 'blank query') and return if parsed_params.blank?

    query_param = "(#{parsed_params})"
    filter = WorkspaceFilterValidation.new(query_param)
    render_errors(filter.errors, filter.error_options) and return unless filter.valid?
    params[:query] = filter.query
  end

  def fetch_items_from_es
    result = handle_es_search_errors do
      workspace_filter = Filter::WorkspaceEsFilter.new(params)
      workspace_filter.filter
    end
    return :fallback if result == :error
    workspaces, @meta_info = result
    workspaces
  end
  def handle_es_search_errors(&block)
    yield
  rescue => e
    Rails.logger.error("ES Search Error for account #{Account.current.id}: #{e.message}")
    NewRelic::Agent.notice_error(
      e,
      custom_params: { account_id: Account.current.id, context: 'Error in Client ES Filter Search' }
    )
    :error # Explicitly indicate an error occurred
  end

  # This method sanitizes and prepares query parameters for Ember.js frontend compatibility.
  # It supports two input paths:
  # 1. If `params[:filter]` is present, it loads a saved filter's YAML data and extracts the query hash.
  # 2. If `params[:query_hash]` is present, it converts it from the frontend format to a backend-compatible format.
  # Finally, it remaps and cleans relevant parameters for use in backend services.
  def sanitize_params_for_index
    load_filters
    if params[:query_hash].present? || params[:data_hash].present?
      search_hash = params[:query_hash] || params[:data_hash].map(&:to_h)&.to_json
      system_format = ::Workspaces::WorkspaceQueryHelper.new(JSON.parse(search_hash), nil).to_system_format
      params[:query_hash] = system_format.to_json
    end
    ParamsHelper.assign_and_clean_params({
                                           query_hash: :data_hash,
                                           order_type: :wf_order_type,
                                           order_by: :wf_order
                                         }, params)
    ParamsHelper.normalize_order_by(params)
  rescue JSON::ParserError => e
    Rails.logger.error("Error occurred while parsing query hash params with message #{e.message}")
    render_errors({ errors: 'Incorrect query hash'})
  end

  def load_filters
    if es_supported_for_public_api?
      # If the call is for public API and supports ES filtering, we set default filter parameters.
      # This will ensure that the public API always returns a consistent set of results and overrides any filter params from the client.
      # Additional filtering can be applied by the client using the FQL in `query` parameter.
      params[:filter] = 'all'
      params[:order_type] = 'desc'
      params[:order_by] = 'created_at'
    end
    load_filter_query_hash if params[:filter].present? && params[:query_hash].blank? && params[:data_hash].blank?
  end

  def load_filter_query_hash
    if default_filter_selected?
      assign_default_filter_query_hash
    else
      assign_custom_filter_query_hash
    end
  end

  private

  def es_supported_for_public_api?
    @es_supported_for_public_api ||= !Current.private_api? && WorkspaceStrategies::Helpers::Workspace.fetch('es_search_supported?')
  end

  def default_filter_selected?
    CustomWorkspaceFilter.default_visible_filters.include?(params[:filter])
  end

  def assign_default_filter_query_hash
    params[:query_hash] = CustomWorkspaceFilter.default_filter[params[:filter]].to_json
  end

  def assign_custom_filter_query_hash
    filter = CustomWorkspaceFilter.find_by(id: params[:filter])
    return if filter&.data.blank?

    parsed_yaml = parse_filter_data(filter.data)
    query_hash = parsed_yaml[:data_hash]
    params[:query_hash] = query_hash.to_json if query_hash
  rescue Psych::SyntaxError => e
    Rails.logger.error("YAML parsing error in Wf::Filter##{params[:filter]}: #{e.message}")
    render_errors({ errors: 'Invalid filter configuration' }) and return
  end

  def parse_filter_data(data)
    return data unless data.is_a?(String)

    YAML.safe_load(
      data,
      permitted_classes: [Symbol, Hash, ActiveSupport::HashWithIndifferentAccess],
      aliases: true
    )
  end
  def make_current
    @item.make_current
  end

  # For ESM cases we accept state as string "active","draft"
  # However, for MSP case, since its of dropdown type in formserv, we need to read it as integer string
  # Below method checks if valid state string is present , if not it checks for integer string
  # Else it returns nil
  def resolve_state(state, entity)
    return nil if state.blank?

    if state.is_a?(String) && entity::WORKSPACE_STATE.key?(state.to_sym)
      entity::WORKSPACE_STATE[state.to_sym]
    elsif state.to_s.match?(/\A\d+\z/) # Ensures state is a valid integer string
      state.to_i
    else
      nil
    end
  end

  # Finds the display_id of the adjacent record based on the given direction.
  # If direction is 'DESC', it finds the previous record (with a smaller id).
  # If direction is 'ASC' (or anything else), it finds the next record (with a larger id).
  # Returns nil if there is no adjacent record.
  def find_adjacent(direction)
    operator = (direction == 'DESC') ? '<' : '>'
    scoper.unscope(:order).where(['display_id %s %s AND state != %s' % [operator, @item.display_id, Workspace::ARCHIVED_STATE]]).order(display_id: direction).limit(1).pick(:display_id)
  end

  # Verifies and normalizes the previous and next workspace IDs.
  # Updates instance variables @previous_workspace and @next_workspace
  # by converting them to integers if they are valid; otherwise sets them to nil.
  def verify_adjacent_workspace_id
    @previous_workspace = update_workspace_id(@previous_workspace)
    @next_workspace = update_workspace_id(@next_workspace)
  end

  # When the prev workspace is Global Workspace we should return nil as we should not allow navigation to Global workspace
  def update_workspace_id(workspace_id)
    (workspace_id.present? && !%w[-1 1].include?(workspace_id.to_s)) ? workspace_id.to_i : nil
  end

  def validate_risk_threshold_params
    permitted_keys = RiskThresholdValidation::REQUIRED_KEYS.keys.to_h { |k| [k.to_s, []] }
    request_params = params.slice(:change_risk_mapping).permit(change_risk_mapping: permitted_keys).to_h.symbolize_keys
    validator = RiskThresholdValidation.new(request_params)
    render_custom_errors(validator, true) && return unless validator.valid?
  end

  # Checks if seeded clients can be edited
  # We block the edits for public APIs for all seeded client
  # For private APIs we check depending on the field that is being updated
  def validate_edit_allowed
    return unless Client::SEEDED_CLIENT_DISPLAY_IDS.include?(@item.display_id)
    render_request_error(:update_not_allowed, 403) and return unless Current.private_api? || Client::READ_ONLY_CLIENT_DISPLAY_IDS.exclude?(@item.display_id)
    render_request_error(:update_not_allowed_for_field, 403) if field_edit_blocked?
  end

  # Checks if seeded clients corresponding fields are allowed to be updated
  # We cannot edit a global workspace(1)
  # We cannot edit name email_domains and support_portal of default client(2)
  # We cannot mark default client's(3) support_portal to nil.
  def field_edit_blocked?
    case @item.display_id
    when Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      true
    when Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      params[cname].key?(:name) || params[cname].key?(:email_domains) || params[cname].key?(:support_portal_id)
    when Client::MSP_CLIENT_DISPLAY_ID
      params[cname].key?(:support_portal_id) && params[cname][:support_portal_id].blank?
    else
      false
    end
  end
end
