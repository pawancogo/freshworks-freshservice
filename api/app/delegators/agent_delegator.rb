class AgentDelegator < BaseDelegator
  include AgentsHelper
  include Users::Helper

  validate :validate_active_agent, if: -> { @item.present? }
  validate_for_account :department_ids_validation, mode: :itsm, if: -> { @department_ids.present? }
  validate_for_account :msp_department_ids_validation, mode: :msp, if: -> { @department_ids.present? }
  validate :view_all_tickets_validation, if: -> { @department_head && !errors.include?(:department_ids) }
  validate :validate_scoreboard_level_id, if: -> { self.agent.try(:scoreboard_level_id) && @scoreboard_level_id }
  validate :validate_reporting_manager_id, if: -> { @reporting_manager_id }
  validate :validate_location_id, if: -> { @location_id }
  validates :custom_field, custom_field: { custom_field: {
    validatable_custom_fields: proc { Account.current.contact_form.custom_drop_down_fields },
    drop_down_choices: proc { Account.current.contact_form.custom_dropdown_field_choices.each_with_object({}) { |(key, array_values), obj| obj[key.to_s] = array_values.map { |value| CGI.unescapeHTML(value) } } },
    required_attribute: :required_for_admin
  }
  }
  validate :validate_uniqueness_of_external_id, if: -> { @external_id && (external_id_changed? || @item.external_id != @external_id) }
  validate :validate_user_emails, if: -> { @primary_email }
  validate_for_account :validate_client_mapping, mode: :msp, if: -> { @belongs_to_workspace_ids.present? }
  validate :validate_work_schedule_id, if: -> { @work_schedule_id && Account.current.route_iq_enabled? }
  validate :validate_work_schedule_privilege, if: -> { @work_schedule_id && Account.current.route_iq_enabled? }
  validate :validate_workload_config_privilege, if: -> { @workload_configs && Account.current.route_iq_enabled? }


  def initialize(record, item = nil, current_user, action)
     @primary_email = record[:primary_email]
     @role_ids = record[:role_ids]
     @member_of = record[:member_of]
     @observer_of = record[:observer_of]
     @department_ids = record[:department_ids]
     @department_head = record[:department_head] if record[:department_head]
     @scoreboard_level_id = record[:scoreboard_level_id]
     @reporting_manager_id = record[:reporting_manager_id]
     @location_id = record[:location_id]
     @roles = record[:roles]
     @workspace_id = record[:workspace_id]
     @workspace_ids = record[:workspace_ids]
     @work_schedule_id = record[:work_schedule_id]
     @workload_configs = record[:workload_configs]
     @external_id = record[:external_id]
     @belongs_to_workspace_ids = record[:belongs_to_workspace_ids]
     check_params_set(record[:custom_fields]) if ParamsHelper.hash_like?(record[:custom_fields])
     @user_id = item.user_id
     @current_user = current_user
     @item = item
     @action = action.to_sym
   super(item.user)
  end

  def validate_user_emails
    unless WorkspaceStrategies::Helpers::Agent.fetch('email_domain_validation', @primary_email)
      errors.add(:email, :client_email_domain, email_domain: @primary_email.split('@').last)
      return
    end
    user_email = Account.current.user_emails.find_by(email: @primary_email)
    if user_email.present? && user_email.user_id != @user_id
      errors.add(:email, :"Email has already been taken")
    elsif Account.current.freshid_org_v2_enabled? && Account.current.login_with_alias? && email_alias_already_taken(@primary_email)
        errors.add(:email, :'Email is already assigned as an alias for another user')
    end
  end

  def validate_client_mapping
    if @belongs_to_workspace_ids.length == Client::NUMBER_OF_CLIENT_ALLOWED_FOR_USERS
      errors.add(:belongs_to_workspace_ids, message: :workspace_not_found, workspace_id: @belongs_to_workspace_ids.first) unless @belongs_to_workspace_ids.first == Client::MSP_CLIENT_DISPLAY_ID.to_s
    else
      errors.add(:belongs_to_workspace_ids, message: :workspace_limit_exceed)
    end
  end

  def validate_group_removal
    # Do not allow member group to be removed if that is the group with the ONLY role
    current_groups = @item.member_observer_groups.pluck(:group_id)
    new_groups = (@member_of || []) + (@observer_of || [])
    member_groups_to_be_removed = current_groups - new_groups
    return true if member_groups_to_be_removed.empty?

    other_roles_exist = @item.user.user_roles.where("group_id not in (?) OR group_id is NULL", member_groups_to_be_removed).exists?
    return unless !other_roles_exist && !(@roles || @role_ids)
    member_groups_with_roles = @item.user.user_roles.where(group_id: member_groups_to_be_removed).pluck(:group_id)
    errors.add(:member_of, message: :cannot_remove_member_groups, list: member_groups_with_roles.join(', '))
  end

  def department_ids_validation
    # we can't add this 'if statement' in the initialize as @department_ids is used in view_all_tickets_validation as well and will fail for cases like department_ids = []
    return if @department_ids.blank?
    depts = Itil::Department.get_departments_by_ids(@department_ids.join(","), Account.current).map(&:first)
    diff = @department_ids - depts
    errors.add(:department_ids, :department, departments: diff.join(',')) if diff.any?
  end

  def msp_department_ids_validation
    if @department_ids.length == Client::NUMBER_OF_DEPARTMENT_ALLOWED_FOR_USERS
      errors.add(:department_ids, :department, departments: @department_ids.join(', ')) unless Account.current.msp_client.department_ids.include?( @department_ids.first )
    else
      errors.add(:department_ids, message: :department_limit_exceeded, allowed_department_count: Client::NUMBER_OF_DEPARTMENT_ALLOWED_FOR_USERS)
    end
  end

  def view_all_tickets_validation
    # @user_id will only be populated for update. We do not need to check the db for create.
    # But even for update if department_ids is passed as empty, lets not check the db.
    depts = Account.current.department_users.where(user_id: @user_id).pluck(:department_id) if @user_id && @department_ids.nil?
    # (@user_id.nil? && @department_ids.blank?)  -- create use case
    # ( (!@user_id.nil?) && @department_ids.blank? && depts.blank?) -- update use case
    errors.add(:department_head, (Account.current.features_included?(:msp_plugin) ? :view_all_tickets_msp : :view_all_tickets)) if (@user_id.nil? && @department_ids.blank?) || ( (!@user_id.nil?) && @department_ids.blank? && depts.blank?)
  end

  def validate_scoreboard_level_id
    level_id = Account.current.scoreboard_levels.index(agent.level) + 1
    errors.add(:scoreboard_level_id, :scoreboard_level, level_id: level_id) if @scoreboard_level_id < level_id
  end

  def validate_reporting_manager_id
    valid_manager = WorkspaceStrategies::Helpers::Agent.fetch('reporting_manager_validation', @reporting_manager_id)
    errors.add(:reporting_manager_id, :reporting_manager, reporting_manager: @reporting_manager_id) unless valid_manager
  end

  def validate_location_id
    cmdb_locations = WorkspaceStrategies::Scoper::Base.new(mod: :cmdb_locations, workspace: Account.current.workspaces.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID)).call
    valid_location = cmdb_locations.exists?(id: @location_id)
    errors.add(:location_id, :location, location: @location_id) unless valid_location
  end

  def validate_work_schedule_id
    work_schedule = Account.current.work_schedules.find_by(id: @work_schedule_id)
    return if work_schedule
    errors.add(:work_schedule_id, :work_schedule_not_found, work_schedule_id: @work_schedule_id)
  end

  def validate_workload_config_privilege
    can_manage = current_user.manage_workload_configs_privilege?
    errors.add(:access_denied, :access_denied) unless can_manage
  end

  def validate_uniqueness_of_external_id
    return unless Account.current.all_users.exists?(external_id: @external_id)

    errors.add(:external_id, :duplicate_external_id, duplicate_external_id: @external_id)
  end

  def current_user
    @current_user
  end

  def current_account
    Account.current
  end

  def validate_work_schedule_privilege
    can_manage = current_user.manage_work_schedule_privilege?
    errors.add(:access_denied, :access_denied) unless can_manage
  end

  def validate_active_agent
    return unless @item&.user.deleted
    department_text = (Account.current.features_included?(:msp_plugin) ? 'Company' : 'Department')
    error_msg = Workspace.multi_workspace_mode? ? :deactivated_agent_error_with_ws : :deactivated_agent_error
    errors.add(:role_ids, message: error_msg, department: department_text, code: 'operation_not_allowed') if @role_ids.present? || @roles.present?
    errors.add(:department_ids, message: error_msg, department: department_text, code: 'operation_not_allowed') if @department_ids.present?
    errors.add(:group_ids, message: error_msg, department: department_text, code: 'operation_not_allowed') if @member_of.present? || @observer_of.present?
    errors.add(:workspace_ids, message: error_msg, department: department_text, code: 'operation_not_allowed') if @workspace_ids.present?
  end
end
