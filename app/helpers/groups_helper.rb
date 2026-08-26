module GroupsHelper
	
    def onboarding_groups 
		current_account.employee_onboarding_groups
	end

    def get_technicians_and_escalate_to(account_id, escalate_to_id)
        technicians = [{id: '',value: "#{t('none')}",text: "#{t('none')}" }]
        technicians += if current_account.multi_workspace_mode?
                           Workspace.current.agents.includes(:user).map { |user| {id: user.user_id, value: user.name, text: user.name} }
                       else
                           Agent.technician_list(account_id).map { |user| {id: user.id, value: user.name, text: user.name} }
        end
        escalate_to = technicians.select { |tech| tech[:id] == escalate_to_id }.first || {id: "", text: "", value: ""}
        return technicians, escalate_to
    end

    def get_awaiting_approval_agents(group)
        pending_members, pending_observers, pending_leaders = [], [], []
        return [pending_members, pending_observers, pending_leaders] unless current_account.secret_groups_enabled?
        await_approvals = group.approval_module_mappings.agent_actions.requested.group_by(&:actionable_data)
        group_users = group.agent_groups.index_by(&:user_id).transform_values { |agent_group| agent_group.observer }
        current_account.technicians.includes(:work_schedule).where('users.id IN (?)', await_approvals.keys).reorder('users.name ASC,users.string_uc02 ASC').each do |user|
            approval_mapping = await_approvals[user.id].first
            temp_agent = {
                id: user.id.to_s,
                value: escape_javascript(user.name),
                text: "#{user.name} (#{user.email})",
                awaiting_approval: true,
                is_leader: approval_mapping.leader_added?,
                grant_leader: approval_mapping.grant_leader?,
                approval_mapping_id: approval_mapping.id,
                work_schedule_name: user.work_schedule&.name
            }
            user_array = if approval_mapping.agent_added?
                (approval_mapping.added_agent_type == :member) ? pending_members : pending_observers
            elsif approval_mapping.grant_leader?
                group_users[user.id] ? pending_observers : pending_members
            end
            user_array << temp_agent
            pending_leaders << user.id if approval_mapping.leader_added?
        end
        [pending_members, pending_observers, pending_leaders]
    end

    def name_email(user)
        "#{user.name} (#{user.email})"
    end
end
