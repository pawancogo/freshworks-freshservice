class ApiAgentsController < ApiApplicationController
  include Gamification::GamificationUtil
  include Freshid::CallbackMethods
  include Freshid::V2::HelperMethods
  include FilterHelper
  include Agents::EsmAgentGroupsAndRolesSanitize
  include RolesConcern
  include UserDepartmentHelper
  include UserLocationHelper
  include UserDepartmentLocationValidator
  include AgentsHelper
  include Helpdesk::FreshvisualsHelper
  include Users::Helper
  include StrongParams::User
  include Helpdesk::Utils::LocaleMethods
  include GettingStarted::AccountOnboardingConcern
  include UserPermissionConcern
  include TimeTracking::RenderConcern
  include ::PortalSelector::ControllerMethods

  before_action :after_build_object, only: [:create]
  before_action :validate_agent_and_contact_privilege, only: [:convert_to_requester]
  before_action :validate_only_group_leader, only: [:destroy, :forget, :convert_to_requester], if: -> { Account.current.secret_groups_enabled? }
  before_action :delegator_validation, only: [:create, :update]
  before_action :validate_and_assign_license_type, only: [:update]
  before_action :set_approval_mapping_hash, only: [:create, :update]
  before_action :validate_workspaces_in_roles, only: [:map_workspace_groups_and_roles, :map_workspace_roles], if: -> { Account.current.msp_client_acl? }
  before_action_for_account :validate_workspaces_combination, only: [:map_workspace_groups_and_roles, :map_workspace_roles], mode: :itsm, if: -> { Account.current.msp_client_acl? }
  before_action :validate_workspace_manage_privilege, only: [:map_workspace_groups_and_roles, :map_workspace, :map_workspace_roles, :map_workspace_groups, :unmap_workspace, :map_groups_and_roles_workspace_bulk_update, :create_bulk_agents_in_workspace], unless: -> { Account.current.msp_client_acl? }
  before_action :validate_for_manage_privilege, only: [:map_workspace, :map_workspace_groups, :unmap_workspace, :map_groups_and_roles_workspace_bulk_update, :create_bulk_agents_in_workspace], if: -> { Account.current.msp_client_acl? }
  before_action :can_update_availability_mode?, only: [:update_availability_mode]
  before_action_for_account :check_restricted_view_privilege, only: [:get_user_roles_with_scope_of_workspace], mode: :itsm
  before_action_for_account :check_restricted_view_privilege_msp, only: [:get_user_roles_with_scope_of_workspace], mode: :msp, unless: -> { Account.current.msp_client_acl? }
  before_action :check_for_deactivated_user?, only: [:map_workspace_groups_and_roles, :map_workspace, :map_workspace_roles, :map_workspace_groups]
  before_action :validate_user_workspace_mapping, only: [:map_workspace_roles, :map_workspace_groups, :unmap_workspace]
  before_action :validate_global_workspace, only: [:map_workspace, :unmap_workspace]
  before_action :validate_role_params, only: :map_workspace_roles
  before_action :validate_groups_params, only: :map_workspace_groups
  before_action :validate_department_params, :check_for_deactivated_agent, only: :update_agent_departments
  before_action :only_group_leader?, :only_gatekeeper_in_restricted?, only: :unmap_workspace
  before_action :only_workspace_gatekeeper?, only: [:destroy, :forget, :convert_to_requester]
  before_action :validate_business_agent_license, only: [:reactivate]
  before_action :validate_user_limit, only: :map_groups_and_roles_workspace_bulk_update
  before_action :validate_agent_addition_limit, :validate_agent_role, only: :create_bulk_agents_in_workspace
  before_action :validate_analytics_reports_params, only: :analytics_reports
  before_action :check_for_requesters, only: :map_groups_and_roles_workspace_bulk_update
  before_action :log_role_id_usage, only: [:create, :update, :reactivate], unless: -> { private_api? }
  before_action :can_set_theme_preference, :sanitize_theme_pref_params, only: [:set_theme_preference]
  before_action :can_toggle_holiday_theme, only: :toggle_holiday_theme
  before_action :validate_entity_per_page, only: :entity_per_page
  before_action :set_locale, only: [:achievement_details]
  after_action :save_onboarding_progress, only: [:create_bulk_agents_in_workspace], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service
  before_action :validate_current_instance, only: [:forget, :destroy]
  before_action :validate_availability_update_mode, only: [:update_availability_mode]
  before_action :restrict_freshworks_support_agent, if: -> { Account.current.er_fw_support_mode? }, only: [:update, :destroy, :forget, :convert_to_requester]

  WORKSPACE_ALLOWED_ACTIONS = [:assumable_agents, :get_user_roles_with_scope_of_workspace, :achievement_details, :get_list_of_elevated_and_blocked_permission, :entity_per_page].freeze
  DEPRECATED_ATTRIBUTES = [:ticket_scope, :problem_scope, :change_scope, :release_scope, :group_ids, :role_ids].freeze

  def index
    super
    return render_service_errors(@service_errors) if @service_errors
    skill_count_map = fetch_agent_with_skills if current_account.itsm_irp_agent_skills? && params['include_skill_count'] && private_api?
    view = private_api? ? :private_api : :api_v2
    options = {view: view, root: :agents, skill_count_map: skill_count_map, include_skill_count: params['include_skill_count']}
    options[:meta] = { total_count: @total_count || @items.count } if private_api? && current_account.route_iq_enabled?
    render_blueprint(AgentBlueprint, @items, options)
  end

  def show
    super
    view = private_api? ? :private_api : :api_v2
    render_blueprint(AgentBlueprint, @item, { view: view, root: :agent })
  end

  def me
    render_blueprint(AgentBlueprint, @item, {view: :api_v2, root: :agent})
  end

  def create
    ActiveRecord::Base.transaction do
      user_params = params[cname]['user_attributes']
      agent_params = params[cname].except('user_attributes')
      user_params['helpdesk_agent'] = true
      user_params['custom_field'] = @custom_fields if @custom_fields.present?
      agent_params.merge!({approval_mapping_hash: @approval_accessor})
      @create_user = UserCreateService.new({user_params: user_params, agent_params: agent_params, portal_selection: current_portal_selection}).call
      raise ActiveRecord::Rollback unless @create_user
      @item = @create_user.agent
      @create_agent = @item if @item.persisted?
      raise ActiveRecord::Rollback unless @create_agent
      raise ActiveRecord::Rollback and return unless esm_data_validation_and_updation(@old_params, false, true)
    end
    render_custom_errors(@item) and return unless @create_agent
    render_custom_errors(@item.user) and return unless @create_user
    return if !@valid_roles_and_groups || !@valid_workspace_limit
    status = membership_approval_sent? ? 202 : 201
    render_blueprint(AgentBlueprint, @item.reload, {view: :api_v2, root: :agent}, status, send(:api_agent_url, @item.id))
  end

  def update
    ActiveRecord::Base.transaction do
      @item.user.skip_freshid = true if @item.user.deleted?
      raise ActiveRecord::Rollback and return unless esm_data_validation_and_updation(@old_params, false, false)
      user_params = params[cname]['user_attributes']
      user_params['custom_field'] = @custom_fields if @custom_fields.present?
      @update_user = UserUpdateService.new({ user_params: user_params, user_id: @item.user_id, portal_selection: current_portal_selection }).call
      raise ActiveRecord::Rollback unless @update_user
      @item = @update_user.agent
      @item.user.reload
      @item.approval_mapping_hash = @approval_accessor
      @update_agent = @item.update(params[cname].except(:user_attributes))
      raise ActiveRecord::Rollback unless @update_agent
    end
    return if !@valid_roles_and_groups && !@valid_workspace_limit
    render_custom_errors(@item.user) and return unless @update_user
    render_custom_errors(@item) and return unless @update_agent
    @item.reload
    @item.user.assign_attributes(params[cname]["user_attributes"].slice(*User::freshid_user_attributes_const)) if freshid_attr_present? && !@item.user.deleted?
    status = membership_approval_sent? ? 202 : 200
    render_blueprint(AgentBlueprint, @item, {view: :api_v2, root: :agent}, status)
  end

  #Agent deactivation
  def destroy
    user = @item.user
    if user.deactivate_agent!
      render_blueprint(AgentBlueprint, @item, {view: :api_v2, root: :agent})
    else
      Rails.logger.info "Agent deactivation failed due to :: #{user.errors.full_messages}"
      render_base_error(I18n.t("js_translations.deactivation.failed_deactivation"), 400)
    end
  end

  def forget
    user = @item.user
    if user.make_customer(via_forgot: true) and user.forget(agent: true)
      head 204
    else
      render_errors(user.errors)
    end
  end

  def reactivate
    user = @item.user
    unless @item.deactivated_agent?
      render_base_error(I18n.t("js_translations.deactivation.already_active"), 400) && return
    end
    if user.reactivate_agent!(current_portal)
      @item.reload
      render_blueprint(AgentBlueprint, @item, {view: :api_v2, root: :agent})
    else
      @name_mapping ||= {}
      render_custom_errors user
    end
  end

  def convert_to_requester
    @user = @item.user
    if @user.make_customer
      render_blueprint(UserBlueprint, @user, {view: :api_v2, root: :requester})
    else
      Rails.logger.info "Agent convert to requester failed due to :: #{@user.errors.full_messages}"
      render_base_error(I18n.t("js_translations.deactivation.failed_convert_to_req"), 400)
    end
  end

  def update_availability_mode
    agent_updated = ::ServiceObjects::Agent::AvailabilityModeUpdater.new(agent: @item, availability_mode: params[:availability_mode]).call
    if agent_updated
      render_blueprint(AgentBlueprint, @item, {view: :availability_fields, root: nil})
    else
      render_base_error(I18n.t(:'flash.agents.availability_mode_update_failure'), 400)
    end
  end

  def assumable_agents
    render_request_error(:access_denied, 403) && return if current_user.try(:id) != params[:id].to_i
    res_assumable_agents = current_user.agent.assumable_agents(current_portal).inject([]) do |result, user_rec|
      result << { id: "#{user_rec.id}", value: "#{user_rec.name}", text: "#{user_rec.name}" }
    end

    @json_response = res_assumable_agents.to_json
    render "/json_response"
  end

  def get_user_roles_with_scope_of_workspace
    result = get_agent_workspace_info(params[:workspace_id])
    @json_response = result.to_json
    render "/json_response"
  end

  def update_agent_departments
    result = {}
    if params[cname][:department_users_attributes].present? && params[cname][:department_head].boolean?
      department_head_set = params[cname][:department_head] != @item.user.department_head
      params[cname][:department_users_attributes][:create_department_users] = true unless department_head_set
      @item.user.department_users_attributes = params[cname][:department_users_attributes]
      UserUpdateService.new({ user_params: params[cname].slice(:department_head), user_id: @item.user_id }).call if department_head_set
      result["success"] = true
    else
      result["error"] = "required attributes are not present in param"
    end
    @json_response = result.to_json
    render "/json_response"
  end

  def create_bulk_agents_in_workspace
    return create_bulk_agents_in_workspace_v1 unless current_account.invite_agents_v2_enabled?
    invited_agents = params[:invited_agents]
    invited_emails = invited_agents.map { |agent| agent[:email] }
    existing_agent_emails = current_account.users.where(email: invited_emails).pluck(:email)
    failed_client_validation_emails = WorkspaceStrategies::Helpers::Agent.fetch('agent_email_domain_validation', invited_emails)

    success_agents = []
    failed_agents = []
    @bulk_agents_action = true
    @bulk_agents_action_errors = []

    invited_agents.each do |agent|
      agent_email = agent[:email]
      next if existing_agent_emails.include?(agent_email) || failed_client_validation_emails.include?(agent_email)
      user_hash = {
        user: {
          email: agent_email,
          helpdesk_agent: true
        }
      }
      agent[:workspace_id] = params[:workspace_id]
      user_hash[:user].merge!(WorkspaceStrategies::Helpers::Agent.fetch('workspace_user_attributes'))
      @user = UserCreateService.new({user_params: user_hash[:user], portal_selection: current_portal_selection}).call

      agent_info_persisted = false
      if @user
        @item = @user.agent
        render_formatted_errors(@bulk_agents_action_errors) && return unless map_workspace_groups_and_roles_helper(agent.except(:email))
        agent_info_persisted = true
      end

      if agent_info_persisted
        success_agents << agent_email
      else
        failed_agents << agent_email
      end
    rescue => e
      failed_agents << agent_email
      Rails.logger.error "Error creating agent: #{agent_email} #{e.message}"
      NewRelic::Agent.notice_error(e)
    end
    response = {
      failed_agents: failed_agents,
      success_agents: success_agents,
      existing_agents: existing_agent_emails,
      failed_client_validation_agents: failed_client_validation_emails
    }

    @json_response = response.to_json
    render '/json_response', status: :ok
  end

  def map_groups_and_roles_workspace_bulk_update
    @bulk_agents_action_errors = []
    successful_user_ids = []
    @bulk_agents_action = true
    @agents = Account.current.agents.where("user_id in (?)", params[:user_ids])
    if @agents.present?
      @agents.each do |agent|
        begin
          @item = agent
          @user = @item.user
          is_agent_mapped = map_workspace_groups_and_roles_helper
          raise('privilege failed during agent addition') if !is_agent_mapped && @bulk_agents_action_errors.empty?
          successful_user_ids << @user.id
        rescue StandardError => e
          @bulk_agents_action_errors << { field: 'agent_id', user_id: @user.id, message: "Agent #{agent.id} #{e.message}" }
          Rails.logger.error "Error while updating agent in Workspace #{@item.inspect}, #{e.message} : #{e.backtrace}"
          NewRelic::Agent.notice_error(e)
        end
      end
    else
      @bulk_agents_action_errors << { message: I18n.t('catalog.service_request.invalid_emails') }
    end
    if @bulk_agents_action_errors.present?
      @json_response = { errors: @bulk_agents_action_errors, successful_user_ids: successful_user_ids }.to_json
      render '/json_response', status: :expectation_failed and return
    end
    @json_response = WorkspaceBlueprint.render_as_hash(@workspace, { view: :private_api, root: 'workspaces'})
    @json_response = @json_response.deep_stringify_keys!.to_json
    render '/json_response', status: :ok
  end

  def map_workspace_groups_and_roles
    return unless (Account.current.msp_client_acl? && params[cname][:roles].present?) ? map_multi_ws_groups_and_roles_helper : map_workspace_groups_and_roles_helper
    response = {}
    workspace_id = WorkspaceStrategies::Helpers::AgentGroup.fetch('multi_ws_group_mapping?') ? nil : params[cname][:workspace_id]
    response[:member_of] = @item.agent_groups.members_of_agent_workspace(workspace_id)
    response[:observer_of] = @item.agent_groups.observer_of_agent_workspace(workspace_id) if current_account.agent_assignability_enabled?
    response[:roles_info] = @item.user.user_roles_with_scope(workspace_id, true)
    response[:meta] = construct_meta(response[:roles_info]) if Account.current.msp_client_acl?
    @json_response = response.to_json
    render "/json_response"
  end

  # Use this helper method when multiple roles with different workspace_ids are passed in the same API call
  def map_multi_ws_groups_and_roles_helper
    @item.user.workspace_privileges.reload # data initialization missing after bulk agent creation

    # Extract all unique workspace IDs from roles and ensure workspace privileges exist for each
    workspace_ids = extract_workspace_ids_from_roles

    # Use preloaded data and find_or_initialize_by for each workspace
    workspace_ids.each do |workspace_id|
      @item.user.workspace_privileges.find_or_initialize_by(workspace_id: workspace_id)
    end

    return false unless validate_map_workspace_groups_and_roles_params
    roles = map_ws_user_roles

    # Group roles by workspace_id and process each workspace
    roles_by_workspace = roles.group_by { |role| role[:workspace_id] }

    begin
      # Reconcile global workspace group mappings once when groups are provided
      reconcile_global_workspace_agent_groups(@item, @member_of, @observer_of)

      roles_by_workspace.each do |workspace_id, workspace_roles|
        groups_roles_info_param = { workspace_id: workspace_id, member_of: @member_of, observer_of: @observer_of, roles: workspace_roles, agent_id: @item.id }
        Agents::MapGroupsAndRoles.new(current_user, groups_roles_info_param).update_agent
      end

      # Remove workspace privileges that are no longer associated with any roles
      remove_unmapped_workspaces(workspace_ids) if Account.current.msp_account_with_client_acl?
    rescue => e
      Rails.logger.error "Failed to update agent: #{e.message} backtrace: #{e.backtrace}"
      raise ActiveRecord::Rollback
    end
    true
  end

  def map_workspace_groups_and_roles_helper(validatable_params = params[cname])
    @item.user.workspace_privileges.reload # data initialization missing after bulk agent creation
    @item.user.workspace_privileges.find_or_initialize_by(workspace_id: validatable_params[:workspace_id])
    return false unless validate_map_workspace_groups_and_roles_params(validatable_params)
    roles = map_user_roles
    groups_roles_info_param = params.slice(:workspace_id).presence
    groups_roles_info_param ||= params[cname]&.slice(:workspace_id)
    groups_roles_info_param.merge!(member_of: @member_of, observer_of: @observer_of, roles: roles, agent_id: @item.id)
    Agents::MapGroupsAndRoles.new(current_user, groups_roles_info_param).update_agent
    remove_unmapped_workspaces([validatable_params[:workspace_id]]) if Account.current.msp_account_with_client_acl?
    true
  end

  def check_for_requesters
    return true if params['user_licenses'].blank?
    workspace_requester_to_agent(requester_helper(params['user_ids'], params['user_licenses']))
  end

  def preferences
    return render_request_error(:bad_request, 400) unless current_account.freddy_translations_enabled?
    current_user.update(preferences_permitted_params)
  end

  def preferences_permitted_params
    params[cname].permit(:auto_translate_disabled)
  end

  def map_workspace
    workspace_priv = @user.workspace_privileges.new({user_id: @item.user_id, workspace_id: params[cname][:workspace_id]})
    if workspace_priv.save
      render_blueprint(AgentBlueprint, @item, {view: :api_v2, root: :agent})
    else
      render_custom_errors(workspace_priv)
    end
  end

  def unmap_workspace
    if @workspace_priv.destroy
      head :no_content
    else
      render_custom_errors(@workspace_priv)
    end
  end

  def map_workspace_roles
    build_user_role_attributes
    params[cname][:user_attributes][:user_roles_attributes].each do |role_hash|
      RoleAssignmentService::Create.new({role_hash: role_hash.to_h, user_obj: @user}).call
    end
    render_custom_errors(@workspace_priv) and return unless @workspace_priv.save
    populate_agent_group_privilege
    result = @item.user.user_roles_with_scope(params[cname][:workspace_id], true)
    @json_response = result.to_json
    render "/json_response"
  end

  def map_workspace_groups
    set_approval_mapping_hash
    build_ag_groups
    @item.approval_mapping_hash = @approval_accessor
    if @item.save
      response = {}
      response[:member_of] = @item.agent_groups.members_of_agent_workspace(params[cname][:workspace_id])
      response[:observer_of] = @item.agent_groups.observer_of_agent_workspace(params[cname][:workspace_id]) if current_account.agent_assignability_enabled?
      @json_response = response.to_json
      render "/json_response"
    else
      render_custom_errors(@item)
    end
  end

  def get_list_of_elevated_and_blocked_permission
    privileged_workspaces = current_user.user_workspaces(:manage_workspace).map(&:display_id) |
      current_user.user_workspaces(:view_agents).map(&:display_id)
    result = @item.user.user_roles.includes(:role).each_with_object({}) do |user_role, hsh|
      workspace_id = current_account.workspace_level_permissions? ? user_role.workspace_id : Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      next unless privileged_workspaces.include?(workspace_id)
      hsh[workspace_id] ||= []
      hsh[workspace_id] << user_role.elevated_permissions
    end
    @json_response = result.to_json
    render '/json_response'
  end

  def achievement_details # todo: need to add this archived check in privilege association itself
    render_blueprint(WorkspacePrivilegeBlueprint, @item.workspace_privileges.non_global.exclude_archived_ws.includes(:level, workspace: :achieved_quests), { view: :achievement_info, root: :achievement_info })
  end

  def analytics_reports
    resp = agent_reports_count(@item.user_id)
    render_request_error(:reports_count_api_failed, resp.code, error_msg: resp.body) and return unless resp.success?
    resp_body = JSON.parse(resp.body)['response']
    @json_response = {reports: [], total: resp_body['PRIVATE'].to_i + resp_body['NON_PRIVATE'].to_i}.to_json
    render '/json_response'
  end

  def toggle_holiday_theme
    # Used for apply, cancel & toggle theme.
    @item.holiday_theme_enabled = params[:opt_out_of_theme].blank? && !@item.holiday_theme_enabled?
    @item.user.update_columns(text_uc01: @item.user.text_uc01.deep_merge(agent_preferences: { holiday_theme_enabled: @item.preferences[:holiday_theme_enabled] }))

    @json_response = {
      theme_enabled: @item.preferences[:holiday_theme_enabled],
      theme_id: current_account.main_portal_from_cache.theme_id
    }.to_json
    render '/json_response'
  end

  def entity_per_page
    @item.user.update_columns(text_uc01: @item.user.text_uc01.deep_merge(agent_preferences: { per_page_count: params[cname][:per_page_count] }))
    head :no_content
  end

  def set_theme_preference
    current_user.theme_preference = @theme_preference
    current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { theme_preference: @theme_preference }))
    current_user.send(:capture_audit_changes_for_privacy, {theme_preference: current_user.theme_preference})
    current_user.publish_audit_for_privacy(current_user.agent?)
    head :no_content
  end

  def running_timer
    access_denied and return unless current_user.id == params[:id].to_i

    handle_tt_errors do
      tt_response = ::TimeTracking::ProxyService.new({}, build_running_timer_path, 'get').perform
      return render_no_running_timer if tt_response.blank?

      parsed_response = JSON.parse(tt_response).deep_symbolize_keys
      # Agent can have only one running timer at a time, so we fetch the first element
      time_entry = parsed_response.dig(:time_entries)&.first
      return render_no_running_timer unless time_entry

      render_data(transform_time_entry_for_mobile(time_entry))
    end
  end

  private

  def allowed_permit_action?
    [:create, :update, :update_agent_departments].include?(action_name.to_sym)
  end

  def permit_params
    params[nscname] = params[nscname].except(:member_list).permit(*accessible_permit_keys) # for agent field
  end

  def validate_entity_per_page
    head :forbidden and return unless current_user.id == params[:id].to_i
    params[cname].permit(*AgentConstants::PER_PAGE_COUNT_FIELD)
    per_page_count_validation = PerPageCountValidation.new(params[cname], @item)
    render_errors(per_page_count_validation.errors, per_page_count_validation.error_options ) unless per_page_count_validation.valid?
  end

  def fetch_agent_with_skills
    agent_ids = @items.map(&:user_id)
    return {} if agent_ids.blank?
    service = ::SkillCore::AgentSkills::SkillCount.new(params: agent_ids)
    result = service.call
    result.success? ? result.response.transform_keys(&:to_i) : {}
  end
  def can_toggle_holiday_theme
    # allowing agent to toggle only for themselves
    head :forbidden unless current_account.holiday_theme? && !current_account.subscription_from_cache.trial? && current_user.id == params[:id].to_i
  end

  def validate_analytics_reports_params # flag check, account level check, count param check
    @json_response = {reports: []}.to_json
    render '/json_response' unless current_account.features_included?(:freshvisuals) && params[:only].eql?('count')
  end

  def validate_current_instance
    return unless Account.current.current_instance&.cloned?

    @response_data = { message: 'action not supported in sandbox' }
    render '/response', status: :forbidden
  end

  def validate_business_agent_license
    return unless @item.business_agent?
    @name_mapping = {}
    agent_validation = AgentValidation.new(params[cname], @item, string_request_params?)
    agent_validation.check_business_agent_limit
    render_custom_errors(agent_validation, true) if agent_validation.errors.present?
  end

    def only_group_leader?
      render_base_error(I18n.t(:'flash.agents.only_group_leader_present_in_workspace'), 400) if @item.only_leader_groups(params[cname][:workspace_id]).present?
    end

  def only_workspace_gatekeeper?
    return if @item.only_gatekeeper_workspaces.blank?

    workspace_name = @item.only_gatekeeper_workspaces.map(&:name).join(', ')
    render_base_error(
      I18n.t(:'flash.agents.only_workspace_manager_present_in_workspace'),
      400,
      { agent_name: @item.name, workspace_name: workspace_name }
    )
  end

  def only_gatekeeper_in_restricted?
    return unless @workspace.restricted?
    return unless @item.sole_manager_in_workspace?(@workspace.display_id)

    render_base_error(
      I18n.t(:'flash.agents.only_workspace_manager_present_in_workspace'),
      400,
      { agent_name: @item.name, workspace_name: @workspace.name }
    )
  end

    def validate_role_params
      field = AgentConstants::MAP_ROLE_FIELDS
      params[cname].permit(*(field))
      prepare_array_fields(params[cname].keys.map(&:to_sym) & [:roles])
      agent_role_validator = AgentRoleValidation.new(params[cname], @item)
      render_custom_errors(agent_role_validator, true) and return unless agent_role_validator.valid?(action_name.to_sym)
      @roles_sent = params[cname].key?(:roles)
      @roles = params[cname].delete(:roles) if params[cname].key?(:roles)
      agent_delegator = AgentWorkspaceRoleDelegator.new({roles: @roles, workspace_id: params[cname][:workspace_id]}, @item, @current_user)
      render_custom_errors(agent_delegator, true) unless agent_delegator.valid?
    end

    def validate_groups_params
      field = AgentConstants::MAP_GROUP_FIELDS
      params[cname].permit(*(field))
      prepare_array_fields(params[cname].keys.map(&:to_sym) & [:member_of, :observer_of])
      agent_group_validator = AgentGroupValidation.new(params[cname], @item)
      render_custom_errors(agent_group_validator, true) and return unless agent_group_validator.valid?
      @member_of = params[cname].delete(:member_of)
      @observer_of = params[cname].delete(:observer_of)
      @mem_and_obs = @member_of.to_a + @observer_of.to_a
      agent_group_delegator = AgentWorkspaceGroupDelegator.new({member_of: @member_of, observer_of: @observer_of, workspace_id: params[cname][:workspace_id]}, @item, @current_user)
      render_custom_errors(agent_group_delegator, true) unless agent_group_delegator.valid?
    end

    def validate_department_params
      field = AgentConstants::AGENT_DEPARTMENT_UPDATE_MANDATORY_FIELDS
      params[cname].permit(*(field))
      params[cname][:department_users_attributes][:department_id] = (params[cname][:department_users_attributes][:department_id].split(',').map(&:to_i) & current_account.departments.ids).join(',') if params[cname].dig(:department_users_attributes, :department_id).present?
      agent_dept_validator = AgentDepartmentValidation.new(params[cname], @item)
      @name_mapping = {}
      render_custom_errors(agent_dept_validator, true) and return unless agent_dept_validator.valid?
    end

    def check_for_deactivated_agent
      render_base_error("can't update a deactivate agent", 400)  if @item.user&.deleted?
    end

    def populate_agent_group_privilege
      spec_group_roles = @user.user_roles.where(scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @groups_to_compute_privilege.to_a, workspace_id: params[cname][:workspace_id])
      group_role_hash = {}
      spec_group_roles.each do |user_role|
        group_role_hash[user_role.group_id] = [] if group_role_hash[user_role.group_id].nil?
        group_role_hash[user_role.group_id] << user_role.role_id
      end

      @item.agent_groups.where(group_id: @groups_to_compute_privilege.to_a, workspace_id: params[cname][:workspace_id]).each do |agent_group|
        group_roles = current_account.roles.where(id: group_role_hash[agent_group.group_id])
        agent_group.privileges = union_privileges(group_roles).to_s
        agent_group.save
      end
    end

    def validatable_delegator_attributes
      params[cname][:user_attributes].select { |key, value| (params[cname][:user_attributes].delete(key); true) if AgentConstants::VALIDATABLE_DELEGATOR_ATTRIBUTES.include?(key) }
    end

    def freshid_attr_present?
      User::freshid_user_attributes_const.any? { |attr| params[cname][:user_attributes].key?(attr.to_s) }
    end

    def delegator_validation
      @custom_fields = params[cname][:user_attributes][:custom_field]
      @item.user.assign_attributes(validatable_delegator_attributes) unless @item.new_record?
      delegator_params = {
        custom_fields: @custom_fields,
        primary_email: params[:email] || params[cname][:user_attributes][:email],
        roles: @roles || params[cname][:user_attributes][:roles],
        role_ids: @role_ids || params[cname][:user_attributes][:role_ids],
        workspace_ids: @workspace_ids,
        department_ids: @department_ids,
        department_head: params[cname][:user_attributes][:department_head],
        member_of: @member_of || params[cname][:member_of].presence || params[cname][:group_ids].presence,
        observer_of: @observer_of || params[cname][:observer_of],
        location_id: params[cname][:user_attributes][:location_id],
        scoreboard_level_id: params[:scoreboard_level_id],
        reporting_manager_id: params[cname][:user_attributes][:reporting_manager_id],
        external_id: params[cname][:user_attributes][:external_id],
        work_schedule_id: params[cname][:user_attributes][:work_schedule_id],
        workload_configs: params[cname][:user_attributes][:workload_configs_attributes]
      }
      if params.dig(cname, :user_attributes, :workspace_users_attributes)
        additional_params = WorkspaceStrategies::Helpers::Agent.fetch(
          'additional_params_for_agent_create',
          params[cname][:user_attributes][:workspace_users_attributes][:workspace_id],
          false
        )
        delegator_params.merge!(additional_params)
      end
      agent_delegator = AgentDelegator.new(delegator_params, @item, @current_user, params[:action])
      render_custom_errors(agent_delegator, true) and return unless agent_delegator.valid?
      return if delegator_params.slice(:member_of, :observer_of).blank?
      agent_group_delegator = AgentWorkspaceGroupDelegator.new(delegator_params, @item, @current_user)
      render_custom_errors(agent_group_delegator, true) and return false unless agent_group_delegator.valid?
    end

    def set_approval_mapping_hash
      return unless @current_account.secret_groups_enabled?
      existing_agent_groups = @item.groups.map(&:id)
      approval_required_groups = account.groups.where(restricted: true, approval_required: true, id: @mem_and_obs, workspace_id: params[cname][:workspace_id] ).map(&:id)
      pending_approvals = account.approval_module_mappings.agent_actions.requested.where(actionable_data: @item.user_id, workspace_id: params[cname][:workspace_id]).map(&:actionable_id)
      new_agent_groups = approval_required_groups - existing_agent_groups - pending_approvals
      new_observer_groups = new_agent_groups & @observer_of.to_a
      new_member_groups = new_agent_groups - new_observer_groups
      @approval_accessor = {}
      @approval_accessor[:member_addition] = new_member_groups
      @approval_accessor[:observer_addition] = new_observer_groups
      @approval_accessor[:cancellation] = pending_approvals - approval_required_groups
    end

    def validate_workspace
      @name_mapping = {}
      @user = @item&.user
      workspace_id = params[:workspace_id] || params.dig(cname, :workspace_id)
      render_base_error(I18n.t(:'flash.agents.workspace_id_not_present'), 400) and return if workspace_id.nil?
      @workspace ||= Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i]
      render_base_error(I18n.t(:'flash.agents.workspace_not_present'), 400) and return if @workspace.nil?
      true
    end

    def validate_role_id
      @role = current_account.roles.find_by(id: params[:role_id])
      render_base_error(I18n.t(:'flash.agents.role_not_present'), 400) if @role.nil?
    end

    def validate_availability_update_mode
      return if ::Agent::AVAILABILITY_UPDATE_MODES.value?(params[:availability_mode])
      render_base_error(I18n.t('flash.agents.invalid_availability_update_mode', valid_modes: ::Agent::AVAILABILITY_UPDATE_MODES.values), 400) and return
    end

    def validate_user_workspace_mapping
      @workspace_priv = @user.workspace_privileges.find_by(workspace_id: params[cname][:workspace_id])
      render_base_error(I18n.t(:'flash.agents.user_not_mapped_to_workspace'), 400) if @workspace_priv.nil?
    end

    def validate_global_workspace
      render_base_error(I18n.t(:'flash.agents.cannot_unmap_map_from_global_workspace'), 400) if @workspace.global_workspace?
    end

    def check_for_deactivated_user?
      render_base_error(I18n.t(:'flash.agents.deactivated_user_cannot_be_mapped'), 400)  if @user.deleted?
    end

    def decorator_options
      super({ name_mapping: (@name_mapping || get_name_mapping) })
    end

    def get_name_mapping
      # will be called only for index and show.
      # We want to avoid memcache call to get custom_field keys and hence following below approach.
      custom_field = index? ? @items.first.try(:user).try(:custom_field) : @item.user.custom_field
      custom_field.each_with_object({}) { |(name, value), hash| hash[name] = CustomFieldDecorator.display_name(name) } if custom_field
    end

    def before_load_object
      render_405_error(['GET']) && return if account.is_sandbox? && current_action?('forget')
    end

    def after_load_object
      # deactivated agent can not be updated via API
      # deactivated agent can not be convert to - agent to requester via API
      # deactivated agent can not be forgotten from API
      # API key cannot be updated for a deactivated agent
      if @item.deactivated_agent?
        render_405_error(['GET']) && return if current_action?('convert_to_requester')
        render_base_error('API key cannot be enabled for a deactivated agent', 400) && return if update? && params[cname].key?(:api_key_enabled)
      end
      if ((destroy? || current_action?('convert_to_requester')) && !User.current.can_edit_agent?(@item)) || (update? && !User.current.can_edit_deleted_agent?(@item)) || (destroy? && User.current.id == @item.user_id)
        Rails.logger.error "API V2 AgentsController Action: #{action_name}, UserId: #{@item.user_id}, CurrentUser: #{User.current.id}"
        render_request_error(:access_denied, 403) && return
      elsif ((current_action?('reactivate') || current_action?('convert_to_requester')) && User.current.id == @item.user_id)
        render_request_error(:access_denied, 403) && return
      elsif (current_action?('reactivate') || current_action?('forget')) && !User.current.can_edit_deleted_agent?(@item)
        render_request_error(:access_denied, 403) && return
      end
    end

    def before_build_object
      params[cname].delete(:group_ids)
      validate_and_assign_license_type
    end

    def load_object
      params[:id] = api_current_user.id if me?
      @item = scoper.find_by(user_id: params[:id])
      log_and_render_404 unless @item
    end

    def after_build_object
      @item.user.flexifield
    end

    def accessible_permit_keys
      track_deprecated_attribute if  deprecated_attributes?
      custom_fields = current_user.editable_custom_contact_fields
      @name_mapping = CustomFieldDecorator.name_mapping(custom_fields)
      custom_fields = @name_mapping.empty? ? [nil] : @name_mapping.values
      field = AgentConstants::FIELDS | ['custom_fields' => custom_fields]
      field |= Workload::Constants::WLM_USER_FIELDS if current_account.workload_management_enabled?
      field |= AgentConstants::WORKSPACE_FIELD
      field |= AgentConstants::DEPRECATED_FIELDS if !current_account.block_agent_deprecated_attrs? || private_api?
      field |= AgentConstants::AGENT_DEPARTMENT_UPDATE_MANDATORY_FIELDS
      field |= AgentConstants::WORKSCHEDULE_FIELD if current_account.route_iq_enabled?
      field
    end

    def validate_params
      ParamsHelper.modify_custom_fields(params[cname][:custom_fields], @name_mapping.invert)
      ParamsHelper.assign_and_clean_params(AgentConstants::CLEAN_PARAMS_MAPPING, params[cname])
      # when workspace id passed as [] it will be converted to nil as part of unsafe-query-generation, have to change back to [], if nil value passed.
      params[cname][:workspace_ids] = [] if params[cname].key?(:workspace_ids) && params[cname][:workspace_ids].nil?
      prepare_array_fields(params[cname].keys.map(&:to_sym) & [:role_ids, :roles,  :group_ids, :member_of, :observer_of, :department_ids, :department_names, :workload_configs])
      agent = AgentValidation.new(params[cname], @item, string_request_params?)
      render_custom_errors(agent, true) and return unless agent.valid?
      return if params[cname].slice(:member_of, :observer_of).blank?
      validate_agent_group_params
    end

    def validate_agent_group_params
      agent_group_validator = AgentGroupValidation.new(params[cname].slice('member_of', 'observer_of', 'workspace_id'), @item)
      render_custom_errors(agent_group_validator, true) and return unless agent_group_validator.valid?
    end

    def sanitize_params
      errors = validate_depart_location_visibility(params)
      render_request_error(errors[:message], 400) && return if errors.present?
      if gamification_feature?(@current_account)
       if params[:scoreboard_level_id]
         params[cname][:scoreboard_level_id] = @current_account.scoreboard_levels[params[:scoreboard_level_id] - 1 ].id
       elsif create?
          params[cname][:scoreboard_level_id] = @current_account.scoreboard_levels[0].id
       end
      end
      params_hash = params[cname]
      params_hash[:email].downcase! if params_hash[:email]
      user_attributes = (AgentConstants::USER_FIELDS) & params_hash.keys
      params_hash[:user_attributes] = params_hash.extract!(*user_attributes)
      params_hash[:user_attributes][:id] = @item.try(:user_id)
      ParamsHelper.assign_checkbox_value(params_hash[:user_attributes][:custom_fields], current_account.contact_form.custom_checkbox_fields.map(&:name)) if params_hash[:user_attributes][:custom_fields]
      ParamsHelper.assign_and_clean_params({custom_fields: :custom_field}, params_hash[:user_attributes])
      @roles_sent = params_hash[:user_attributes].key?(:roles) ? true : false
      @roles = params_hash[:user_attributes].delete(:roles) if params_hash[:user_attributes].key?(:roles)
      @role_ids = params_hash[:user_attributes].delete(:role_ids) if  params_hash[:user_attributes].key?(:role_ids)
      # for providing support of location name and department names, if names exist and ids not exist we create and use that id lines 465 - 471
      params_hash[:department_ids] = [] if action_name.eql?('update') && params_hash.key?(:department_names) && params_hash[:department_names].blank? && params_hash[:department_ids].nil?
      params_hash[:department_ids] = get_department_ids(params_hash[:department_names]) if params_hash[:department_names].present? && params_hash[:department_ids].nil?
      params_hash.delete(:department_names)
      params[cname][:user_attributes][:location_id] = nil if action_name.eql?('update') && params_hash.key?(:location_name) && params_hash[:location_name].blank? && params_hash[:location_id].nil?
      params[cname][:user_attributes][:location_id] = get_location_id(params_hash[:location_name]) if params_hash[:location_name].present? && params_hash[:location_id].nil?
      params_hash.delete(:location_name)
      if params_hash[:department_ids]
        params_hash[:department_ids] =  params_hash[:department_ids].try(:uniq)
        params_hash[:user_attributes][:department_head] = false if action_name.eql?('update') && (!params_hash[:user_attributes].key? "department_head") && ((params_hash[:department_ids] - @item.user.department_ids).present?)
        params_hash[:user_attributes][:department_head] = false if (params[cname].key? "department_ids") && (params[cname][:department_ids].blank?) # to remove the dept_head priv for a user when all depts are being nullified for a user
        params_hash[:user_attributes][:department_users_attributes] = { department_id: params_hash[:department_ids].join(",")}
      end

      params_hash[:user_attributes][:workload_configs_attributes] = params_hash[:user_attributes].delete(:workload_configs) if params_hash[:user_attributes].key?(:workload_configs)
      workspace_ids = WorkspaceStrategies::Helpers::Agent.fetch('additional_params_for_agent_create', params_hash[:user_attributes].delete(:belongs_to_workspace_ids), true)
      params_hash[:user_attributes][:workspace_users_attributes] = { workspace_id: workspace_ids} if workspace_ids.present?
      @old_params = params_hash.dup
      @workspace_ids = params[cname].delete(:workspace_ids)
      @department_ids = params[cname].delete(:department_ids)
      @member_of = params_hash.key?(:member_of) ? params_hash.delete(:member_of) : params_hash[:group_ids]
      @observer_of = params_hash.delete(:observer_of)
      @mem_and_obs = @member_of.to_a + @observer_of.to_a
    end

    def sanitize_theme_pref_params
      @theme_preference = params[:theme_preference]
      render_request_error(:bad_request, 400) unless AgentConstants::THEME_PREFERENCES.include?(@theme_preference)
    end

    def can_set_theme_preference
      render_request_error(:access_denied, 403) unless current_user.id == params[:id].to_i
    end

    def validate_filter_params
      params[:query] = transform_json_query_to_es_format(params[:query]) if current_account.route_iq_enabled? && params.key?(:query) && json_query_format?
      if params.key?(:query)
        params[:query] = params[:query]&.strip
        params[:query] = params[:query][1..- 2].strip if params[:query] =~ /\"(.*)\"/
      end
      params[:query] = combine_ws_id_with_query(params[:query], params[:workspace_id]) if params.key?(:workspace_id) && current_account.route_iq_enabled?
      ParamsHelper.assign_and_clean_params({ work_phone_number: :phone, mobile_phone_number: :mobile, background_information: :description}, params)
      params.permit(*AgentConstants::INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS)
      @agent_filter = AgentFilterValidation.new(params)
      render_errors(@agent_filter.errors, @agent_filter.error_options) unless @agent_filter.valid?
      @db_query_params = @agent_filter.instance_variable_get("@query")
      @search_term = @agent_filter.instance_variable_get("@search_term")
      @es_parsed_params = @agent_filter.instance_variable_get("@es_query")
      @sub_string_search = @agent_filter.instance_variable_get("@sub_string_search")
    end

    def load_objects
      # Preloading user as 'includes' introduces an additional outer join to users table while inner join with user already exists
      if @es_parsed_params || @search_term
        load_objects_with_search
      else
        filtered_scope = agents_filter(scoper).order('users.name', 'users.string_uc02')
        @total_count = filtered_scope.count if current_account.route_iq_enabled?
        super filtered_scope
      end
    end

    def load_objects_with_search
      begin
        load_objects_from_elastic_search
      rescue Exception => e
        load_objects_from_database_with_search(e)
      end
    end

    def load_objects_from_elastic_search
      filter_options = es_filter_options
      filter_options[:with_total_count] = true if current_account.route_iq_enabled?
      es_response = es_model_filter(filter_options)
      set_items_and_count_from_response(es_response)
    end

    def load_objects_from_database_with_search(error)
      Rails.logger.info("ES agent_request timed_out for account_id #{Account.current.id} and user_id #{User.current.id}")
      NewRelic::Agent.notice_error(error)
      fallback_to_db_search
    end

    def fallback_to_db_search
      response = current_account.route_iq_enabled? ? db_agents_filter_with_search_term : db_agents_filter
      set_items_and_count_from_response(response)
    end

    def set_items_and_count_from_response(response)
      if response.is_a?(Hash)
        @items = response[:results]
        @total_count = response[:total_count]
      else
        @items = response
      end
    end

    def assign_protected
      if params[cname][:user_attributes].key?(:role_ids)
        params[cname][:role_ids] = params[cname][:user_attributes][:role_ids]
        # This is to forcefully call user callbacks only when role_ids are there.
        # As role_ids are not part of user_model(it is an association_reader), agent.update won't trigger user callbacks since user doesn't have any change.
        @item.user.send(:attribute_will_change!, :role_ids_changed)
      end
    end

    def agents_filter(agents)
      @agent_filter.conditions.each do |key|
        clause = agents.api_filter(@agent_filter)[key.to_sym] || {}
        agents = agents.where(clause[:conditions])
      end
      agents
    end

    def db_agents_filter
      resp = db_filter_validation(ApiSearchConstants::FQ_FALLBACK_SCHEMA, @db_query_params)
      return service_status if !resp.valid? || department_and_case?(resp.terms)
      query_str = transform_to_db_query(resp.terms)
      db_model_filter(db_filter_options(query_str))
    end

    def db_agents_filter_with_search_term
      if @db_query_params.present?
        resp = db_filter_validation(ApiSearchConstants::FQ_FALLBACK_SCHEMA, @db_query_params)
        return service_status if !resp.valid? || department_and_case?(resp.terms)
        query_str = transform_to_db_query(resp.terms)
      end

      # Combine search_term with existing query if present
      if @search_term.present?
        search_query = build_search_term_query(@search_term, AgentConstants::DEFAULT_SEARCHABLE_FIELDS)
        query_str = combine_queries(query_str, search_query)
      end
      db_model_filter(db_filter_options(query_str))
    end

    def es_filter_options
      @es_params_not_required = true
      filter_options = {
        es_models: ApiSearchConstants::AGENT_ASSOCIATIONS,
        doc_types: ['user'],
        fallback: true
      }
      if @sub_string_search
        filter_options[:context] = :cross_field_search
        filter_options[:freshquery] = @es_parsed_params.present? ? @es_parsed_params + " AND deleted: false" : "deleted: false"
        filter_options[:fallback] = false
      else
        filter_options[:context] = :full_text_search
        append_active_filter_to_es_query
        filter_options[:freshquery] = @es_parsed_params
        filter_options[:fallback] = true
        filter_options[:sort_by] = ApiSearchConstants::SORT_BY
        filter_options[:sort_direction] = ApiSearchConstants::SORT_DIRECTION
      end
      add_es_global_search_filter_options(filter_options) if @search_term.present?
      filter_options
    end

    def add_es_global_search_filter_options(filter_options)
      filter_options[:context] = 'agents_global_search'
      filter_options[:search_term] = @search_term
      filter_options[:user_exclude_id] = nil
    end

    def append_active_filter_to_es_query
      return if @agent_filter.active.nil?

      deleted_filter = "deleted:#{!@agent_filter.active.to_bool}"
      @es_parsed_params = @es_parsed_params.present? ? "#{@es_parsed_params} AND #{deleted_filter}" : deleted_filter
    end

    def db_filter_options(query_str)
      filter_options = {
        query_str: query_str,
        preloader: [:level],
        order_by: 'users.name'
      }

      required_joins = get_required_joins(query_str)
      filter_options[:scoper_join] = required_joins if required_joins.any?
      filter_options[:with_total_count] = true if current_account.route_iq_enabled?
      filter_options
    end

    def get_required_joins(query_str)
      required_joins = []
      required_joins << :department_users if query_str.match?(/department_id\s*[<>=|(is null)]/)
      required_joins << :agent_groups if query_str.match?(/group_id\s*[<>=|(is null)]/)
      required_joins << :workspace_privileges if query_str.match?(/workspace_id\s*[<>=|(is null)]/)
      required_joins
    end

    def transform_to_db_query(query)
      squote_hash = @agent_filter.instance_variable_get("@single_quote")
      query.gsub!(/((\w+|\d+)[\d+\-]*)(?=[\s]\:)/) { |match| (match == 'department_id' || match == 'agent_group_id' || match == 'workspace_id') ? match : "users.#{match}" }
      query.gsub!(/department_id\s*:/, 'itil_department_users.department_id:')
      query.gsub!(/agent_group_id\s*:/, 'agent_groups.group_id:')
      query.gsub!(/workspace_id\s*:/, 'workspace_privileges.workspace_id:')
      decode_db_query_param(query, squote_hash)
    end

    def build_ag_groups
      @approval_required_groups = current_account.secret_groups_enabled? ? current_account.groups.where(workspace_id: params[cname][:workspace_id]).select(&:approval_required?).map(&:id) : {}
      observer_groups, member_groups = @item.nil? ? [[], []] : @item.member_observer_groups.where(workspace_id: params[cname][:workspace_id]).partition(&:observer).map { |item| item.map(&:group_id) }
      new_member_of, new_observer_of = (@member_of || member_groups).to_a, (@observer_of || observer_groups).to_a
      build_agent_group_mappings(new_member_of, new_observer_of)
    end

    def build_agent_group_mappings(new_member_of, new_observer_of)
      @group_privileges, agent_group_hash = get_roles_by_group, []
      all_new_groups = (new_member_of + new_observer_of).uniq
      all_current_groups = @item.nil? ? {} : @item.member_observer_groups.where(workspace_id: params[cname][:workspace_id]).index_by(&:group_id)
      all_new_groups.each do |new_group_id|
        agent_group = all_current_groups[new_group_id]
        next if agent_group.nil? && @approval_required_groups.include?(new_group_id)
        agent_group_hash << {
          id: agent_group&.id,
          group_id: new_group_id,
          leader: agent_group&.leader || false,
          observer: current_observer_status(new_group_id, agent_group),
          privileges: get_agent_group_privilege(agent_group, new_group_id),
          workspace_id: params[cname][:workspace_id]
        }
      end
      removed_groups = all_current_groups.keys - all_new_groups
      removed_groups.each do |removed_group|
        agent_group_hash << { id: all_current_groups[removed_group].id, _destroy: true }
      end
      @item.agent_groups_attributes = agent_group_hash
    end

    def current_observer_status(group_id, agent_group)
      return false if @member_of.present? && @member_of.include?(group_id)
      return true if @observer_of.present? && @observer_of.include?(group_id)
      agent_group&.observer || false
    end

    def get_roles_by_group
      @item.user.user_roles.includes(:role)
      .where(group_id: @groups_to_compute_privilege.to_a, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"])
      .group_by(&:group_id)
      .each_with_object({}) do |key, hash|
        group_id, user_roles = key
        hash[group_id] = user_roles.map { |user_role| user_role.role }
      end
     end

     def get_agent_group_privilege(agent_group, current_group_id)
      return '0' unless Account.current.advanced_access_control_enabled?
      if @groups_to_compute_privilege&.include?(current_group_id)
        @group_privileges.key?(current_group_id) ? union_privileges(@group_privileges[current_group_id]).to_s : '0'
      else
        agent_group&.privileges || '0'
      end
    end

    def build_user_role_attributes
      roles = map_user_roles
      existing_user_roles = {}
      @item.user.user_roles.where(workspace_id: params[cname][:workspace_id]).each { |role| existing_user_roles[role.slice(:role_id, :scope, :group_id, :workspace_id).symbolize_keys] = role[:id] }
      common_roles = existing_user_roles.keys & roles
      roles -= common_roles
      existing_user_roles.except!(*common_roles)
      @item.user.user_roles.where(id: existing_user_roles.values, workspace_id: params[cname][:workspace_id]).each do |role|
        @groups_to_compute_privilege << role.group_id if role.scope == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]
        RoleAssignmentService::Delete.new({user_role_obj: role, user_obj: @item.user}).call
      end
      params[cname][:user_attributes] ||= {}
      params[cname][:user_attributes][:user_roles_attributes] = roles
    end

    def scoper
      current_account.all_agents.includes(
        {department_users: :department},
        {user: [:flexifield, :location, {user_roles: :role}, :member_workspaces, {workspace_privileges: :level}]},
        {account: :approval_module_mappings},
        {workspace_privileges: :level},
        :member_observer_groups, :level
      )
    end

    def me?
      @me ||= current_action?('me')
    end

    def allowed_to_access?
      me? ? true : super
    end

    def validate_for_manage_privilege
      return unless validate_workspace && @workspace.restricted?
      # Check this only for restricted workspace updates
      render_request_error(:access_denied, 403) and return unless current_user.privilege?(:manage_agents, nil, options: { workspace_id: @workspace.display_id })
    end
    alias_method :validate_workspace_manage_privilege, :validate_for_manage_privilege

    def can_update_availability_mode?
      has_manage_availability_privilege = current_user.id == params[:id].to_i || current_user.privilege?(:manage_agent_availability)
      render_request_error(:access_denied, 403) unless has_manage_availability_privilege
    end

    def check_restricted_view_privilege
      return unless validate_workspace && @workspace.restricted?
      # Check this only for restricted workspace updates
      render_request_error(:access_denied, 403) and return unless current_user.privilege?(:view_agents, nil, options: { workspace_id: @workspace.display_id })
    end
    alias_method :check_restricted_view_privilege_msp, :check_restricted_view_privilege

    def set_custom_errors(item = @item)
      ErrorHelper.rename_error_fields(AgentConstants::FIELD_MAPPINGS.merge(@name_mapping), item)
    end

    def error_options_mappings
      @name_mapping.merge(AgentConstants::FIELD_MAPPINGS)
    end

    def union_privileges(roles)
      return "0" if roles.nil?
      all_privileges = roles.map { |r| r.privileges.to_i }.inject(0, :|)
      exclude_unaccessible_privileges(all_privileges, @item)
    end

    def render_blueprint(blueprint, data, options = {}, status = 200, location = nil)
      @json_response = blueprint.render(data, options)
      render '/json_response', status: status, location: location
    end

    def validate_only_group_leader
      agent_delegator = SecretGroupDelegator.new({}, @item, @current_user, params[:action])
      render_errors(agent_delegator.errors) unless agent_delegator.valid?
    end

    def membership_approval_sent?
      return false if @approval_accessor.blank?
      return true if @approval_accessor.except(:cancellation).values.flatten.present?
    end

    def get_agent_workspace_info(workspace_id = nil)
      response = {}
      response[:member_of] = member_group_json_response(@item.agent_groups.includes(:group).members_of_agent_workspace(workspace_id)).uniq
      response[:observer_of] = member_group_json_response(@item.agent_groups.includes(:group).observer_of_agent_workspace(workspace_id)).uniq
      response[:roles_and_scope] = @item.user.user_roles_with_scope(workspace_id, true)
      filter_roles_of_it_workspace(response, workspace_id) if @item.user.business_agent?
      response[:meta] = construct_meta(response[:roles_and_scope]) if Account.current.msp_client_acl?
      return response unless current_account.secret_groups_enabled?
      response[:sole_leader_in_groups] = @item.only_leader_groups.map(&:id)
      pending_member_groups, pending_observer_groups, pending_leader_groups = get_awaiting_approval_groups(@item, true, true, workspace_id)
      response[:pending_member_groups] = pending_member_groups
      response[:pending_observer_groups] = pending_observer_groups
      response[:pending_leader_groups] = pending_leader_groups
      response[:current_workspace_sole_leader_groups] = GroupBlueprint.render_as_hash(@item.only_leader_groups(workspace_id) || [], view: :leader_groups)
      return response
    end

    def extract_workspace_ids_from_roles
      params[cname][:roles].flat_map { |role| role[:workspace_ids] }.uniq
    end

    def validate_workspaces_in_roles
      @name_mapping = {}
      @user = @item.user
      return unless validate_workspace
      invalid_role_ids = []
      roles = params[cname][:roles]

      roles.each do |role|
        ws_ids = role[:workspace_ids]
        invalid_role_ids << role[:role_id] if ws_ids.blank?
      end
      render_base_error(:workspace_ids_not_in_role, :bad_request, role_ids: invalid_role_ids) and return false if invalid_role_ids.present?
      true
    end

    def validate_workspaces_combination
      role_workspace_ids = Array(params.dig(cname, :roles)).flat_map { |role| role[:workspace_ids] }.compact.uniq
      render_base_error(:workspace_id_mismatch, :bad_request, workspace_id: params[cname][:workspace_id]) and return false if role_workspace_ids.any? { |ws_id| ws_id != params[cname][:workspace_id] }
    end

    def construct_meta(roles_and_scope)
      workspace_ids = roles_and_scope.flat_map { |role| role[:workspace_ids] }.uniq
      {
        workspaces: construct_workspaces_meta(workspace_ids)
      }
    end

    def construct_workspaces_meta(workspace_ids)
      workspaces = current_account.workspaces_from_cache_by_display_ids.slice(*workspace_ids).values
      WorkspaceBlueprint.render_as_hash(workspaces, view: :workspace_association)
    end

  def filter_roles_of_it_workspace(response, workspace_id)
    if ba_in_it_workspace?(workspace_id)
      response[:excluded_roles] = current_account.roles.where(role_type: Role::ROLE_TYPES[:admin]).ids
    elsif non_it_primary_workspace?(workspace_id)
      response[:excluded_roles] = current_account.roles.select { |role| role.privilege?(:admin_tasks) }.map(&:id)
    end
  end

  def validate_and_assign_license_type
      return unless params[cname].key?(:license_type)
      if current_account.business_agent_type_addon?
        params[cname][:license_type] = Agent::LICENSE_TYPE_REVERSE_MAPPING[params[cname][:license_type]].to_s
      else
        params[cname].delete(:license_type)
      end
    end

    def admin_module
      true
    end

    def fetch_current_workspace
      workspace_id = params[:workspace_id] || params.dig(cname, :workspace_id)
      @current_workspace ||= begin
                              if workspace_id
                                workspace = Account.current.workspaces.visible_include_global.find_by(display_id: workspace_id)&.make_current
                                validate_workspace and return if workspace.nil?
                                workspace
                              else
                                workspace = Account.current.global_workspace_from_cache&.make_current
                                return if workspace.nil?
                                workspace
                              end
                            end
    end

    def permissible(workspace_id, permissible_workspace_ids)
      return super unless WORKSPACE_ALLOWED_ACTIONS.include?(action)
      return permissible_workspace_ids.present? if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      permissible_workspace_ids.include?(workspace_id)
    end

    def member_group_json_response(agent_groups = nil)
      return [] if agent_groups.blank?
      return agent_groups.collect { |agent_group| {group_id: agent_group.group_id, restricted_group: agent_group.group.restricted, leader: agent_group.leader } }
    end

    def fetch_or_create_workspace_priv
      workspace_priv = @user.workspace_privileges.find_by(workspace_id: params[cname][:workspace_id])
      if workspace_priv.nil?
        workspace_priv = @user.workspace_privileges.new({user_id: @item.user_id, workspace_id: params[cname][:workspace_id]})
        unless workspace_priv.save
          render_custom_errors(workspace_priv)
          return nil
        end
      end
      return workspace_priv
    end

    def deprecated_attributes?
      current_account.track_user_deprecated_attr? && DEPRECATED_ATTRIBUTES.any? { |k| params[cname].key?(k) }
    end

    def track_deprecated_attribute
      dep_attrs = DEPRECATED_ATTRIBUTES.map(&:to_s)
      Rails.logger.info "TRACK_DEPREACTED_ATTRIBUTE_USAGE: Account #{Account.current.id} #{params[cname].keys & dep_attrs}"
    end

  def log_role_id_usage
    Rails.logger.info("agent_api_with_role_id action:#{action} account_id: #{Account.current.id}") if params[:roles].present? || params[:role_ids].present? || params[cname][:roles].present? || params[cname][:role_ids].present? rescue nil
  end

  # This code is a temporary implementation for V1 and will be discarded after a month or so. - [FS-198447]
  # Todo: invite agent V1 code cleanup
  def create_bulk_agents_in_workspace_v1
    invited_emails = params[:invited_emails]
    existing_agent_emails = current_account.users.where(email: invited_emails).pluck(:email)
    failed_client_validation_emails = WorkspaceStrategies::Helpers::Agent.fetch('agent_email_domain_validation', invited_emails)
    new_agent_emails = invited_emails - existing_agent_emails

    success_agents = []
    failed_agents = []
    @bulk_agents_action = true
    @bulk_agents_action_errors = []

    new_agent_emails.each do |agent_email|
      @user = current_account.users.new
      @item = @user.build_agent
      user_hash = {
        user: {
          email: agent_email,
          helpdesk_agent: true
        }
      }
      user_hash[:user].merge!(WorkspaceStrategies::Helpers::Agent.fetch('workspace_user_attributes'))
      if @user.signup!(user_hash)
        render_formatted_errors(@bulk_agents_action_errors) && return unless map_workspace_groups_and_roles_helper
        success_agents << agent_email
      else
        failed_agents << agent_email
      end
    rescue => e
      failed_agents << agent_email
      Rails.logger.error "Error creating agent: #{agent_email} #{e.message}"
      NewRelic::Agent.notice_error(e)
    end
    response = {
      failed_agents: failed_agents,
      success_agents: success_agents,
      existing_agents: invited_emails - new_agent_emails,
      failed_client_validation_agents: failed_client_validation_emails
    }

    @json_response = response.to_json
    render '/json_response', status: :ok
  end

  def restrict_freshworks_support_agent
    render_request_error(:freshworks_agent_modification_not_allowed, 400) if @item && @item.freshworks_support_agent?
  end

  def build_running_timer_path
    rest_url = ::TimeTracking::Constants::TimeEntry::TIME_ENTRY_REST_API[:running_timer][:rest_url] % { user_id: params[:id] }
    "#{::TimeTracking::Constants::TimeEntry::TT_BASE_URI}/#{rest_url}"
  end

  def transform_time_entry_for_mobile(time_entry)
    ::TimeTracking::Transformers::TimeEntry::PrivateShowTransformer.new(
      { time_entry: time_entry },
      { view: :private_show, root: :time_entry, mobile_view: true }).call
  end

  def render_no_running_timer
    render_data({ time_entry: nil })
  end

  def render_data(data)
    @json_response = data.to_json
    render '/json_response'
  end
end
