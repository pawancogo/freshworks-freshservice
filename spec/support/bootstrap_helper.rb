module Ember::BootstrapHelper

  def agents_groups_pattern(agents, groups)
    {
      agents: agents_list(agents),
      groups: groups_list(groups)
    }
  end

  def agents_list(agents)
    agents.each_with_object([]) do |agent, list|
      member_of_arr = agent.agent_groups.each_with_object([]) do |obj, arr|
        arr << obj.group_id if obj.group.agent_group? && !obj.observer
      end
      group_ids = agent.agent_groups.each_with_object([]) do |obj, arr|
        arr << obj.group_id if obj.group.agent_group?
      end
      hash = {
        'business_agent' => agent.business_agent?,
        'deleted' => agent.deleted?,
        'email' => agent.email,
        'group_ids' => group_ids,
        'id' => agent.id,
        'member_of' => member_of_arr,
        'mobile' => agent.mobile,
        'name' => agent.name,
        'phone' => agent.phone,
        'time_zone' => agent.time_zone,
        'work_schedule_id' => agent.work_schedule_id
      }
      hash['workspace_ids'] = agent.workspace_ids
      list << hash
    end
  end

  def groups_list(groups)
    groups.each_with_object([]) do |group, list|
      hsh = {
        'id' => group.id,
        'name' => group.name,
        'agent_ids' => group.agent_ids,
        'auto_ticket_assign' => group.ticket_assign_type?
      }
      hsh['ocs_schedule_id'] = group.ocs_schedule_id if Account.current.oncall_scheduling_enabled?
      hsh['workspace_id'] = group.workspace_id
      list << hsh
    end
  end

end
