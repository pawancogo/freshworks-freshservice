# frozen_string_literal: true
module Agents::EsmAgentGroupsAndRolesSanitize
  def esm_data_validation_and_updation(agent_params = params[cname], from_import = false, skip_clear_filters_cache_callback = false)
    load_current_agent
    if @workspace_ids
      @valid_workspace_ids = validate_workspace_ids(agent_params, from_import)
      unless @valid_workspace_ids
        render_custom_errors(@agent) unless from_import
        return false
      end
    end
    if Account.current.msp_client_acl? && !from_import && !validate_role_workspace_params
      render_custom_errors(@agent)
      return false
    end
    @valid_roles_and_groups = sanitize_role_and_group_params(agent_params, from_import)
    return false unless @valid_roles_and_groups
    removed_workspace_ids = build_workspace_mapping_attributes(agent_params) if @workspace_ids
    @valid_workspace_limit = validate_workspace_limit(agent_params, from_import)
    unless @valid_workspace_limit
      render_custom_errors(@agent) unless from_import
      return false
    end
    create_workspace_privileges(skip_clear_filters_cache_callback)
    EsmAgentUpdate::MapGroupsAndRolesToAgents.new().perform({params: @workspace_data, current_user_id: current_user.id, removed_workspace_ids: removed_workspace_ids })
    true
  end

  private

  def load_current_agent
    @agent = @item.is_a?(Agent) ? @item : ( @item.agent.nil? ? @item.reload.agent : @item.agent)
  end

  def create_workspace_privileges(skip_clear_filters_cache_callback)
    @workspace_ids.each do |workspace_id|
      @agent.user.workspace_privileges.find_or_create_by(workspace_id: workspace_id) do |privilege|
        privilege.skip_clear_filters_cache_callback = skip_clear_filters_cache_callback
      end
    end
  end

  def normalize_import_error_keys(error_key, from_import)
    # This is a workaround since certain keys aren't present in agent_import.errors.roles
    member_of_keys = [:only_group_leader_present].freeze
    if from_import && member_of_keys.include?(error_key)
      "agent_import.errors.#{error_key}"
    else
      "agent_import.errors.roles.#{error_key}"
    end
  end

  def build_workspace_mapping_attributes(agent_params)
    existing_workspace_ids = @agent.user.workspace_privileges.map(&:workspace_id) - [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    common_workspaces = @workspace_ids & existing_workspace_ids
    @workspace_ids -= common_workspaces
    existing_workspace_ids -= common_workspaces
    @agent.user.workspace_privileges.where(workspace_id: existing_workspace_ids).each do |workspace_privilege|
      @agent.user.workspace_privileges.destroy(workspace_privilege)
    end
    remove_global_workspace if Account.current.msp_client_acl?
    existing_workspace_ids
  end

  def remove_global_workspace
    return unless @workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

    user = @item.is_a?(Agent) ? @item.user : @item
    user.user_roles.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).find_each(&:destroy)
    user.agent_groups.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).find_each do |agent_group|
      agent_group.privileges = '0'
      agent_group.save!
    end
    user.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).save
  end

  # Reconciles agent_group mappings in the Global workspace (display_id = 1):
  # - Adds missing mappings for groups in member_of/observer_of
  # - Removes mappings for groups not present in member_of/observer_of
  # - Updates observer flag when it changes between member/observer lists
  #
  # @param agent [Agent] The agent record whose groups need to be reconciled
  # @param member_of [Array<Integer>] group ids where the agent is a member
  # @param observer_of [Array<Integer>] group ids where the agent is an observer
  # @return [void]
  def reconcile_global_workspace_agent_groups(agent, member_of, observer_of)
    return unless WorkspaceStrategies::Helpers::AccountSignup.fetch('msp_account?')

    member_of, observer_of = member_of.to_a, observer_of.to_a if Current.private_api?
    existing_member_groups = agent.agent_groups.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer: false).index_by(&:group_id)
    existing_observer_groups = agent.agent_groups.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer: true).index_by(&:group_id)
    update_global_group_mappings(agent, existing_member_groups, member_of, false)
    update_global_group_mappings(agent, existing_observer_groups, observer_of, true)
  end

  def update_global_group_mappings(agent, existing_groups, desired_ids, observer)
    desired_ids ||= []
    # Remove stale mappings
    (existing_groups.keys - desired_ids).each { |group_id| existing_groups[group_id].destroy } if desired_ids.present? || Current.private_api?

    # Upsert desired mappings
    desired_ids.each do |group_id|
      next if existing_groups.key?(group_id)
      ag = agent.agent_groups.build(group_id: group_id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer: observer)
      ag.save!
    end
  end

  def sanitize_role_and_group_params(agent_params, from_import)
    @workspace_data = {}
    sanitize_role_params if @roles.present?
    sanitize_group_params(agent_params) if @member_of || @observer_of
    handle_primary_workspace_mapping(agent_params, from_import)
    reconcile_global_workspace_agent_groups(@agent, @member_of, @observer_of) if Account.current.msp_account_with_client_acl? && !from_import && (@member_of.present? || @observer_of.present?)
    collect_existing_groups_from_global_workspace if Account.current.msp_account_with_client_acl? && !from_import
    @workspace_data.each do |_workspace_id, workspace_data|
      add_existing_groups_to_workspace_data(workspace_data) if Account.current.msp_account_with_client_acl? && !from_import
      return false unless validate_map_workspace_groups_and_roles_params(workspace_data["#{@agent.id}"], from_import)
      workspace_data["#{@agent.id}"][:roles] = Account.current.msp_client_acl? ? map_ws_user_roles : map_user_roles(agent_params) if @roles.present?
    end
    true
  end

  def collect_existing_groups_from_global_workspace
    @existing_member_groups = @agent.agent_groups.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer: false).pluck(:group_id)
    @existing_observer_groups = @agent.agent_groups.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer: true).pluck(:group_id)
  end

  def add_existing_groups_to_workspace_data(workspace_data)
    workspace_data["#{@agent.id}"][:member_of] = @existing_member_groups if workspace_data["#{@agent.id}"][:workspace_id] == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && workspace_data["#{@agent.id}"][:member_of].blank?
    workspace_data["#{@agent.id}"][:observer_of] = @existing_observer_groups if workspace_data["#{@agent.id}"][:workspace_id] == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && workspace_data["#{@agent.id}"][:observer_of].blank?
  end

  def validate_role_workspace_params
    validation_state = role_workspace_validation_state
    return true unless validation_state

    add_role_workspace_error(validation_state)
    false
  end

  def role_workspace_validation_state
    invalid_combinations = []
    @roles.each do |role|
      return :conflicting_params if conflicting_workspace_params?(role)
      return :missing_params if missing_workspace_params?(role)

      if invalid_workspace_combination_for_role?(role)
        invalid_combinations << role[:role_id]
        break
      end
    end
    return { type: :invalid_combinations, role_ids: invalid_combinations } if invalid_combinations.any?

    nil
  end

  def conflicting_workspace_params?(role)
    role.key?(:workspace_ids) && role.key?(:workspace_id)
  end

  def missing_workspace_params?(role)
    return false unless Account.current.msp_account_with_client_acl?

    !role.key?(:workspace_id) && !role.key?(:workspace_ids)
  end

  def invalid_workspace_combination_for_role?(role)
    return false if Account.current.msp_account_with_client_acl?

    role[:workspace_ids].length > 1
  end

  def add_role_workspace_error(validation_state)
    @agent.errors.add(:roles, :invalid_workspace_data_in_roles) if [:conflicting_params, :missing_params].include?(validation_state)
    @agent.errors.add(:roles, :invalid_workspace_combinations, role_ids: validation_state[:role_ids], nested_field: :workspace_ids) if validation_state.is_a?(Hash)
  end

  def sanitize_role_params
    account_roles = current_account.roles.each_with_object({}) { |role, role_type_mapping| role_type_mapping[role.id] = role.role_type }
    @roles.each do |role|
      role_type = account_roles[role[:role_id]]
      WorkspaceStrategies::Helpers::UserRole.fetch('transform_role_workspace_params', role: role, role_type: role_type)
      @workspace_data[role[:workspace_id]] = {"#{@agent.id}" => {roles: [], workspace_id: role[:workspace_id]}} if @workspace_data[role[:workspace_id]].blank?
      @workspace_data[role[:workspace_id]]["#{@agent.id}"][:roles] << role
    end
    @agent.workspace_privileges.exclude_archived_ws.map(&:workspace_id).each do |workspace_id|
      next if @workspace_data.dig(workspace_id, "#{@agent.id}", :roles).present? || extracted_workspace_ids_from_roles.include?(workspace_id)
      @workspace_data[workspace_id] = {"#{@agent.id}" => { workspace_id: workspace_id}} if @workspace_data[workspace_id].blank?
      @workspace_data[workspace_id]["#{@agent.id}"][:roles] = []
    end
  end

  def sanitize_group_params(agent_params)
    sanitize_empty_dependents_group_param(:member_of) if agent_params.key?(:member_of) && @member_of.blank?
    sanitize_empty_dependents_group_param(:observer_of) if  agent_params.key?(:observer_of) && @observer_of.blank?

    group_wks_mappings = current_account.groups_from_cache.each_with_object({}) { |group, group_wks_mapping| group_wks_mapping[group.id] = group.workspace_id }
    sanitize_dependents_in_group_param(group_wks_mappings, @member_of, :member_of) if @member_of.present?
    sanitize_dependents_in_group_param(group_wks_mappings, @observer_of, :observer_of) if @observer_of.present?
  end

  def sanitize_empty_dependents_group_param(dependent)
    @agent.user.workspace_privileges.exclude_archived_ws.each do |workspace_privilege|
      workspace_id = workspace_privilege.workspace_id
      next if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID || (WorkspaceStrategies::Helpers::AccountSignup.fetch('msp_account?') && extracted_workspace_ids_from_roles.include?(workspace_id))
      @workspace_data[workspace_id] = {"#{@agent.id}" => { workspace_id: workspace_id}} if @workspace_data[workspace_id].blank?
      @workspace_data[workspace_id]["#{@agent.id}"][dependent] = []
    end
  end

  def sanitize_dependents_in_group_param(group_wks_mappings, dependent_instance, dependent)
    dependent_instance.each do |dep|
      workspace_id = group_wks_mappings[dep] if group_wks_mappings[dep].present?
      if @workspace_data[workspace_id].blank?
        @workspace_data[workspace_id] = {"#{@agent.id}" => {workspace_id: workspace_id}}
        @workspace_data[workspace_id]["#{@agent.id}"][dependent] = []
      end
      (@workspace_data[workspace_id]["#{@agent.id}"][dependent] ||= []) << dep
    end
    @agent.workspace_privileges.exclude_archived_ws.map(&:workspace_id).each do |workspace_id|
      next if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID || extracted_workspace_ids_from_roles.include?(workspace_id)
      next if @workspace_data.dig(workspace_id, "#{@agent.id}", dependent).present?
      @workspace_data[workspace_id] = {"#{@agent.id}" => { workspace_id: workspace_id}} if @workspace_data[workspace_id].blank?
      @workspace_data[workspace_id]["#{@agent.id}"][dependent] = []
    end
  end

  def handle_primary_workspace_mapping(agent_params, from_import)
    primary_workspace_id = current_account.workspaces.primary_workspace.display_id
    global_workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    if @workspace_ids.present?
      @workspace_ids << primary_workspace_id if @workspace_data.key?(primary_workspace_id) && @workspace_ids.exclude?(primary_workspace_id)
      @workspace_ids << global_workspace_id if @workspace_data.key?(global_workspace_id) && @workspace_ids.exclude?(global_workspace_id)
    elsif !@workspace_ids
      workspace_ids = @agent.user.workspace_privileges.exclude_archived_ws.pluck(:workspace_id)
      if @workspace_data.key?(primary_workspace_id) && workspace_ids.exclude?(primary_workspace_id)
        @workspace_ids = workspace_ids
        @workspace_ids << primary_workspace_id
      end
      @workspace_ids = [global_workspace_id] if Account.current.msp_account_with_client_acl? && @roles.present? && @workspace_data.key?(global_workspace_id) && @workspace_ids.blank?
    end
  end

  def validate_workspace_ids(agent_params, from_import)
    # Workspace names would be converted to workspace ids array when coming from import. Hence not required to validate import here
    @agent.errors.add(:workspace_ids, I18n.t(:'flash.agents.workspace_ids_should_be_array')) and return false if !@workspace_ids.is_a?(Array)
    return true if @workspace_ids.blank?

    return false unless validate_sole_ws_manager(from_import)

    validity = WorkspaceStrategies::Helpers::UserRole.fetch('validate_workspace_ids', workspace_ids: @workspace_ids)
    return true if validity[:success]

    set_failed_item(:workspace_ids, validity[:message], validity[:options]) and return false if from_import
    @agent.errors.add(:workspace_ids, I18n.t(validity[:message], **validity[:options])) and return false
  end

  def validate_sole_ws_manager(from_import)
    # Restrict unmap workspace if agent is only_gatekeeper_workspace

    agent_sole_gatekeeper_workspace_ids = @agent.only_gatekeeper_workspaces.map(&:display_id)
    unmap_sole_gatekeeper_workspace_ids = agent_sole_gatekeeper_workspace_ids - @workspace_ids

    return true if unmap_sole_gatekeeper_workspace_ids.blank?

    if from_import
      unmapped_workspace_names_string = unmap_sole_gatekeeper_workspace_ids
                                          .filter_map { |id| @workspace_mapping.invert[id] }
                                          .join(', ')
      set_failed_item(
        :workspace_ids,
        "agent_import.errors.roles.restrict_unmap_workspace_agent_only_gatekeeper",
        { workspace_name: unmapped_workspace_names_string, agent_name: @agent.name }
      )
    else
      validation_message = I18n.t(
        :'agent_import.errors.roles.restrict_unmap_workspace_agent_only_gatekeeper',
        workspace_name: unmap_sole_gatekeeper_workspace_ids.join(', '),
        agent_name: @agent.name
      )
      @agent.errors.add(:workspace_ids, validation_message)
    end
    false
  end

  def validate_map_workspace_groups_and_roles_params(validatable_params = params[cname], from_import = false)
    load_current_agent
    field = AgentConstants::CREATE_OR_UPDATE_AGENT_FIELDS
    validatable_params.permit(*(field)) if validatable_params.is_a?(ActionController::Parameters)
    prepare_array_fields(validatable_params.keys.map(&:to_sym) & [:roles, :member_of, :observer_of]) unless from_import
    prepare_roles_for_promoting_workspace_manager if validatable_params[:promote_as_managers] == true
    prepare_for_workspace_map_validation(validatable_params)
    agent_role_group_format_valid = validate_by_agent_role_and_group_validator(validatable_params, from_import)
    return false unless agent_role_group_format_valid
    agent_role_group_data_valid = validate_by_agent_role_and_group_delegator(validatable_params, from_import)
    return false unless agent_role_group_data_valid
    true
  end

  def validate_by_agent_role_and_group_validator(validatable_params, from_import)
    if validatable_params.slice(:roles).present?
      validator_params = {}
      validator_params["roles"] = @roles
      validator_params["member_of"] = @member_of
      validator_params["observer_of"] = @observer_of
      validator_params["workspace_id"] = validatable_params[:workspace_id]
      validator_params["workspace_ids"] = @workspace_ids
      agent_role_validator = AgentRoleValidation.new(validator_params, @agent, from_import)
      unless agent_role_validator.valid?
        role_error = agent_role_validator.errors.where(:roles).first
        set_failed_item(:roles, "agent_import.errors.roles.self_update") and return false if from_import && role_error.type.eql?(:agent_roles_error)
        import_error_meta = {}
        import_error_meta = {
          from_import: true,
          error_field: :roles,
          error_msg_18n_path:"agent_import.errors.roles.#{role_error.options[:nested_field]}_#{role_error.options[:message]}",
          additional_info: role_error.options[:list] || role_error.options[:expected_data_type]
        } if from_import
        handle_agent_validation_errors!(agent_role_validator, import_meta: import_error_meta)
        return false
      end
      # render_custom_errors(agent_role_validator, true) and return false unless agent_role_validator.valid?
    end

    if validatable_params.slice(:member_of, :observer_of).present?
      agent_group_validator = AgentGroupValidation.new(validatable_params, @agent)
      unless agent_group_validator.valid?
        observer_error = agent_group_validator.errors.where(:observer_of).first
        import_error_meta = {}
        import_error_meta = {
          from_import: true,
          error_field: :observer_of,
          error_msg_18n_path: "agent_import.errors.observer_of.#{observer_error.options[:message]}"
        } if from_import
        handle_agent_validation_errors!(agent_group_validator, import_meta: import_error_meta)
        return false
      end
      # render_custom_errors(agent_group_validator, true) and return false unless agent_group_validator.valid?
    end
    return true
  end

  # Handles agent validation errors during import or individual/bulk user mapping to workspace
  # @param item [Object] The item that has validation errors
  # @param import_meta [Hash] Metadata for import, including error details
  # @return [void]
  def handle_agent_validation_errors!(item, import_meta: {})
    if import_meta[:from_import]
      set_failed_item(import_meta[:error_field], import_meta[:error_msg_18n_path], import_meta[:additional_info])
    elsif @bulk_agents_action
      error_options = build_options(item, true) || {}
      validation_errors = ErrorHelper.format_error(item.errors,  error_options).map do |err|
        err.as_json.merge({ 'user_id' => @agent.user_id })
      end
      Rails.logger.error "Agent validation errors for id: #{@agent.id} errors: #{validation_errors}"
      @bulk_agents_action_errors.push(*validation_errors)
    else
      render_custom_errors(item, true)
    end
  end

  def validate_by_agent_role_and_group_delegator(validatable_params, from_import)
    return true if !@roles_sent && @member_of.nil? && @observer_of.nil?
    delegator_params = {roles: @roles}
    delegator_params[:member_of] = @member_of
    delegator_params[:observer_of] = @observer_of
    delegator_params[:workspace_id] = validatable_params[:workspace_id]
    delegator_params[:workspace_ids] = @workspace_ids
    agent_role_delegator = AgentWorkspaceRoleDelegator.new(delegator_params, @agent, @current_user, from_import)
    # render_custom_errors(agent_role_delegator, true) and return false unless agent_role_delegator.valid?
    unless agent_role_delegator.valid?
      import_error_meta = {}
      if from_import
        delegator_error = agent_role_delegator.errors.where(:roles).first
        list = id_name_mapping(delegator_error.options) if delegator_error.options[:list].present? and (delegator_error.options[:nested_field] == :groups)
        # workspace_id = @workspace_mapping.invert[delegator_error.options[:workspace_id]] if delegator_error.options[:workspace_id].present?
        error_text = delegator_error.options.dig(:nested_field) ? "agent_import.errors.roles.#{delegator_error.options[:nested_field]}_#{delegator_error.options[:message]}" : "agent_import.errors.roles.#{delegator_error.options[:message]}"
        options = delegator_error.options
        additional_info = { agent_name: options[:agent_name], workspace_name: options[:workspace_name] }
                            .compact.presence || options[:workspace_id]
        import_error_meta = {
          from_import: true,
          error_field: :roles,
          error_msg_18n_path: error_text,
          additional_info: list || additional_info
        }
      end
      handle_agent_validation_errors!(agent_role_delegator, import_meta: import_error_meta)
      return false
    end
    return true if @member_of.nil? && @observer_of.nil?
    agent_group_delegator = AgentWorkspaceGroupDelegator.new(delegator_params, @agent, @current_user)
    # render_custom_errors(agent_group_delegator, true) and return false unless agent_group_delegator.valid?
    unless agent_group_delegator.valid?
      import_error_meta = {}
      if from_import
        error = agent_group_delegator.errors.first
        list = id_name_mapping(error.options) if error.options[:list].present?
        workspace_id = @workspace_mapping.invert[error.options[:workspace_id]] if error.options[:workspace_id].present?
        error_text = error.options.dig(:nested_field) ? "agent_import.errors.#{error.attribute}.#{error.options[:nested_field]}_#{error.options[:message]}" : normalize_import_error_keys(error.options[:message], from_import)
        (additional_info ||= {}).merge!(list: error.options[:list]) if error.options[:list].present?
        (additional_info ||= {}).merge!(param: error.options[:workspace_id]) if error.options[:workspace_id].present?
        import_error_meta = {
          from_import: true,
          error_field: error.attribute,
          error_msg_18n_path: error_text,
          additional_info: additional_info
        }
      end
      handle_agent_validation_errors!(agent_group_delegator, import_meta: import_error_meta)
      return false
    end
    true
  end

  def prepare_for_workspace_map_validation(validatable_params)
    @roles_sent = validatable_params.key?(:roles)
    @roles = validatable_params[:roles]
    @member_of = validatable_params[:member_of]
    @observer_of = validatable_params[:observer_of]
    @mem_and_obs = @member_of.to_a + @observer_of.to_a
  end

  def validate_workspace_limit(agent_params, from_import)
    workspace_limit = fetch_workspace_limit_for_agent_import.to_i
    if @workspace_data.count > workspace_limit || (@workspace_ids.present? && @workspace_ids.count > workspace_limit)
      set_failed_item(:workspace_ids, 'flash.agents.workspace_limit_exceeded') and return false if from_import
      @agent.errors.add(:workspace_ids, I18n.t(:'flash.agents.workspace_limit_exceeded')) and return false
    end
    true
  end

  def fetch_workspace_limit_for_agent_import
    redis_key = Itil::RedisKeys::INCREASE_WS_LIMIT_FOR_AGENT_IMPORT % { account_id: Account.current.id }
    redis_value = BaseRedis.get_key(redis_key)
    redis_value || Workspace::WORKSPACE_LIMIT_IN_AGENT_IMPORT
  end

  def map_user_roles(agent_params = params[cname])
    @groups_to_compute_privilege = Set.new
    return unless @roles || @role_ids
    roles = []
    if @roles_sent
      @roles.each do |role|
        if(role[:assignment_scope] == User::TOKEN_MAPPING_BY_KEY[:spec_g])
          @groups_to_compute_privilege.merge(role[:groups])
          role[:groups].uniq.each do |group_id|
            roles << { role_id: role[:role_id], scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group_id, workspace_id: agent_params[:workspace_id] || role[:workspace_id] }
          end
        else
          roles << { role_id: role[:role_id], scope: User::SCOPE_MAPPING_BY_TOKEN[role[:assignment_scope]], group_id: nil, workspace_id: agent_params[:workspace_id] || role[:workspace_id] }
        end
      end
    else
      @role_ids.uniq.each do |role_id|
        roles << { role_id: role_id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"], group_id: nil }
      end
    end
    roles
  end

  def map_ws_user_roles
    @groups_to_compute_privilege = Set.new
    roles = []
    @roles.each do |role|
      if role[:assignment_scope] == User::TOKEN_MAPPING_BY_KEY[:spec_g]
        # Specified groups scope
        @groups_to_compute_privilege.merge(role[:groups])
        role[:groups].uniq.each do |group_id|
          role[:workspace_ids].each do |workspace_id|
            roles << { role_id: role[:role_id], scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id, workspace_id: workspace_id }
          end
        end
      else
        # Entire helpdesk, Member groups and Assigned items scopes
        role[:workspace_ids].each do |workspace_id|
          roles << { role_id: role[:role_id], scope: User::SCOPE_MAPPING_BY_TOKEN[role[:assignment_scope]], group_id: nil, workspace_id: workspace_id }
        end
      end
    end
    roles
  end

  def prepare_roles_for_promoting_workspace_manager(agent_params = params[cname])
    @original_agent_params ||= agent_params.deep_dup
    workspace_id = agent_params[:workspace_id]
    return [] if workspace_id.blank?
    roles_to_be = {}
    scope = AgentConstants::DEFAULT_WORKSPACE_MANAGER_SCOPE
    manager_default_roles = Workspaces::Managers::Base.cached_default_role_ids(@item.license_type.to_sym)

    @user.user_roles.where(workspace_id: workspace_id).each do |role|
      role_hash = role.slice(:role_id, :group_id, :workspace_id).symbolize_keys
      role_hash[:assignment_scope] = User::TOKEN_MAPPING_BY_SCOPE[role.scope]
      role_id = role_hash[:role_id]
      # When workspace agent has groups associated while being promoted to manager, groups in roles need to be retained
      roles_to_be[role_id] ||= role_hash.except(:groups)
      if role_hash[:assignment_scope] == User::TOKEN_MAPPING_BY_KEY[:spec_g] && role_hash[:group_id].present?
        roles_to_be[role_id][:groups] ||= []
        roles_to_be[role_id][:groups] << role_hash[:group_id]
      end
    end

    manager_default_roles.each do |role_id|
      roles_to_be[role_id] ||= {
        role_id: role_id,
        assignment_scope: scope,
        group_id: nil
      }
    end
    roles_to_be.each do |_role_id, role_hash|
      Account.current.msp_client_acl? ? role_hash[:workspace_ids] = [agent_params[:workspace_id]] : role_hash[:workspace_id] = agent_params[:workspace_id]
    end
    @original_agent_params[:observer_of] ||= []
    @original_agent_params[:member_of] ||= []
    existing_member_of = @item.agent_groups.members_of_agent_workspace(workspace_id).pluck(:group_id) - (@original_agent_params[:observer_of])
    existing_observer_of = @item.agent_groups.observer_of_agent_workspace(workspace_id).pluck(:group_id) - (@original_agent_params[:member_of])

    agent_params[:member_of] = (existing_member_of + @original_agent_params[:member_of]).uniq
    agent_params[:observer_of] = (existing_observer_of + @original_agent_params[:observer_of]).uniq

    agent_params[:roles] = roles_to_be.values
  end
  def id_name_mapping(error_options)
    group_name_arr = []
    error_options[:list].to_s.split(',').each do |group_id|
      group_name_arr.push(@groups_mapping.invert[group_id.to_i])
    end
    return group_name_arr.join(', ')
  end

  def remove_unmapped_workspaces(workspace_ids)
    all_current_workspaces = @item.user.user_roles.pluck(:workspace_id)
    workspaces_to_clear = all_current_workspaces - workspace_ids
    return if workspaces_to_clear.blank?

    non_global_to_destroy = workspaces_to_clear - [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    @item.user.workspace_privileges.where(workspace_id: non_global_to_destroy).destroy_all if non_global_to_destroy.any?

    # Keep global workspace privilege; just save to trigger callbacks/scopes.
    return unless workspaces_to_clear.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    @item.user.user_roles.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).find_each(&:destroy)
    # Reset agent_group privileges for global workspace but do not delete memberships
    @item.user.agent_groups.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).find_each do |agent_group|
      agent_group.privileges = '0'
      agent_group.save!
    end
    # Save global workspace privilege to trigger callbacks/scopes population
    @item.user.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).save!
  end

  def extracted_workspace_ids_from_roles
    @extracted_workspace_ids ||= begin
      return [] if @roles.blank?
      @roles.flat_map { |role| role[:workspace_ids] }.uniq
    end
  end
end
