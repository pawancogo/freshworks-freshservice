['group_helper.rb', 'agent_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module GroupsTestHelper
  include GroupHelper
  include AgentHelper
  # Patterns
  def group_pattern(expected_output = {}, group)
    group_json = group_json(expected_output, group)
    group_json[:group][:auto_ticket_assign] = decorate_boolean((expected_output[:auto_ticket_assign] || group.ticket_assign_type))
    group_json
  end

  def group_pattern_without_assingn_type(expected_output = {}, group)
    group_json = group_json(expected_output, group)
    group_json[:group][:auto_ticket_assign] = false
    group_json
  end

  def group_pattern_for_index(expected_output = {}, group)
    group_json = group_json(expected_output, group)
    group_json[:group][:auto_ticket_assign] = (expected_output[:auto_ticket_assign] || group.ticket_assign_type).to_s.to_bool
    group_json
  end

  def group_json(expected_output, group)
    expected_output[:ignore_created_at] ||= true
    expected_output[:ignore_updated_at] ||= true
    response = {
                group: {
                        id: Integer,
                        name: expected_output[:name] || group.name,
                        description: expected_output[:description] || group.description,
                        business_hours_id: expected_output[:business_hours_id] || group.business_calendar_id,
                        escalate_to: expected_output[:escalate_to] || group.escalate_to,
                        unassigned_for: expected_output[:unassigned_for] || (GroupConstants::UNASSIGNED_FOR_MAP.key(group.assign_time)),
                        agent_ids: expected_output[:agent_ids] || expected_output[:members] || members_and_observers(group)[:members],
                        members: expected_output[:members] || members_and_observers(group)[:members],
                        created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
                        updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
                      }
                }
    response[:group].merge!(observers: expected_output[:observers] || members_and_observers(group)[:observers]) if @account.features_included?(:agent_assignability)
    response[:group].merge!(ocs_schedule_id: expected_output[:ocs_schedule_id] || group.ocs_schedule_id ) if @account.features_included?(:oncall_scheduling)
    response[:group].merge!(workspace_id: expected_output[:workspace_id] || group.workspace_id )
    if @account.secret_groups_enabled?
      response[:group].merge!({ restricted: expected_output[:restricted] || group.restricted, leaders: expected_output[:leaders] || members_and_observers(group)[:leaders]})
    end

    if @account.secret_groups_enabled?
      response[:group].merge!({ approval_required: expected_output[:approval_required] || group.approval_required, members_pending_approval: expected_output[:members_pending_approval] || pending_approvals(group)[:members_pending_approval], leaders_pending_approval: expected_output[:leaders_pending_approval] || pending_approvals(group)[:leaders_pending_approval]  })
      response[:group].merge!({ observers_pending_approval: expected_output[:observers_pending_approval] || pending_approvals(group)[:observers_pending_approval]}) if @account.features_included?(:agent_assignability)
    end
    response
  end

  def decorate_boolean(value)
    value ? value.to_s.to_bool : value
  rescue ArgumentError => ex
    value
  end

  # Helpers
  def group_payload
    { group: v1_group_params }.to_json
  end

  def v2_group_payload
    v2_group_params.to_json
  end

  # private

  def agents_ids_array
    agent1 = Agent.first || add_test_agent(@account, role: Role.find_by(name: 'Agent').id).agent
    agent2 = Agent.where('id != ?', agent1.user_id).first || add_test_agent(@account, role: Role.find_by(name: 'Agent').id).agent
    [agent1.user_id, agent2.user_id]
  end

  def agent_ids_csv
    agents_ids_array.join(',')
  end

  def v1_group_params
    { name: Faker::Name.name,  description: Faker::Lorem.paragraph, agent_list: agent_ids_csv }
  end

  def v2_group_params
    { name: Faker::Name.name,  description: Faker::Lorem.paragraph, agent_ids: agents_ids_array }
  end

  private

  def members_and_observers(group)
    @mem_and_obs ||= begin
                        final_members = group.agent_groups.where(observer: false).pluck(:user_id)
                        final_observers = group.agent_groups.where(observer: true).pluck(:user_id)
                        final_leaders = group.agent_groups.where(leader: true).pluck(:user_id)
                        { observers: final_observers, members: final_members, leaders: final_leaders }
                      end
  end

  def pending_approvals(group)
    @pending_approvals ||= begin
                            members_pending_approval = group.approval_module_mappings.requested.where(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_addition, :member_leader_addition)).map(&:actionable_data)
                            observers_pending_approval = group.approval_module_mappings.requested.where(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:observer_addition, :observer_leader_addition)).map(&:actionable_data)
                            leaders_pending_approval = group.approval_module_mappings.requested.where(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_leader_addition, :observer_leader_addition, :grant_leader_permission)).map(&:actionable_data)
                            { members_pending_approval: members_pending_approval, observers_pending_approval: observers_pending_approval, leaders_pending_approval: leaders_pending_approval }
                            end
  end
end
