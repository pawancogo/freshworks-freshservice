module GroupHelper
	def create_group(account, options= {})
    group = account.groups.find_by(name: options[:name])
    return group if group && !options[:create_new]
    name = options[:name] || Faker::Lorem.characters(number: 30)
    business_function = options[:business_function] || "it"
    group = FactoryBot.build(:group, name: name, business_function: business_function)
    group.account_id = account.id
    group.type = "Itil::Cab" if options[:cab]
		group.ticket_assign_type = options[:ticket_assign_type] if options[:ticket_assign_type]
    group.business_calendar_id = options[:business_calendar_id] if options[:business_calendar_id]
    group.restricted = options[:restricted] || false
    group.approval_required = options[:approval_required] || false
    group.ocs_schedule_id = options[:ocs_schedule_id] if options[:ocs_schedule_id]
    group.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
		group.save(validate: false)
    Workspace.current&.clear_workspace_groups_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
		group
	end

  def create_group_with_agents(account, options= {})
    group = account.groups.find_by(name: options[:name])
    return group if group
    name = options[:name] || Faker::Lorem.characters(number: 30)
    business_function = options[:business_function] || "it"
    group = FactoryBot.build(:group, name: name, business_function: business_function)
    group.account_id = account.id
    group.ticket_assign_type = options[:ticket_assign_type] if options[:ticket_assign_type]
    group.business_calendar_id = options[:business_calendar_id] if options[:business_calendar_id]
    group.escalate_to = options[:escalate_to] if options[:escalate_to]
    group.restricted = options[:restricted] || false
    group.approval_required = options[:approval_required] || false
    group.ocs_schedule_id = options[:ocs_schedule_id] if options[:ocs_schedule_id]
    group.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    options[:agent_list]&.each do |agent|
      group.agent_groups.build(user_id: agent, observer: !!(@account.features_included?(:agent_assignability) && options[:observer_list]&.include?(agent)), leader: !!(@account.features_included?(:secret_groups) && options[:leader_list]&.include?(agent)))
    end
    group.save!
    Workspace.current&.clear_workspace_groups_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    group
  end

  def enable_resticted_groups_with_approvals
    @account.features.secret_groups.create
  end

  def remove_resticted_groups_with_approvals
    @account.features.secret_groups.destroy
  end

  def create_approval_mapping_with_approvals(group, options = {})
    group.approval_module_mappings_attributes = [{
      actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[options[:actionable_method] || :disable_restriction],
      approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[options[:approval_status] || :requested],
      actionable_data: options[:actionable_data],
      workspace_id: options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    }]
    group.save
    group.approval_module_mappings.first
  end

  def create_business_calendar(name, account)
    calendar =  account.business_calendar.find_by(name: 'Grp business_calendar')
    unless calendar
      calendar = FactoryBot.build(:business_calendars, name: name, description: Faker::Lorem.sentence(word_count: 2), account_id: account.id, time_zone: "Chennai")
      calendar.save(validate: false)
    end
    calendar
  end

  def create_ws_business_calendar(name, ws_id, account)
    calendar = FactoryBot.build(:business_calendars, name: name, description: Faker::Lorem.sentence(word_count: 2), account_id: account.id, time_zone: "Chennai")
    calendar.workspace_id = ws_id
    calendar.save(validate: false)
    calendar
  end
end
