module Import::Freshdesk::Group

class GroupAgents < Import::FdSax
  element :id
  element "workspace-id", as: :workspace_id
end

class GroupProp < Import::FdSax  
   element :name
   element :description
   element "ticket-assign-type", :as => :ticket_assign_type
   element :id , :as => :import_id
   element "workspace-id", as: :workspace_id
   elements :agent, :as => :agents, :class => GroupAgents
end

def save_group (group_xml,user_hash)
  group_prop = GroupProp.parse(group_xml)
  group = @current_account.groups.where("name = ? or import_id = ?",group_prop.name,group_prop.import_id).first
  unless @filtered_grp_groups.blank?
    if @filtered_grp_groups.exclude?(group_prop.name)
      FsLogger.import("Group #{group_prop.name} skipped because the group is not included in group specific import")
      return [nil, nil] 
    end
  end
  unless group
  group = @current_context.groups.create(name: group_prop.name,
                       :description => group_prop.description,
                       :ticket_assign_type => group_prop.ticket_assign_type,
                       :import_id => group_prop.import_id
                       )
  else
  group.update!({import_id: group_prop.import_id})
  end
  group_prop.agents.each do |agent|
    unless (user_id = user_hash[agent.id])
      Sharding.run_on_replica do
        unless (user_id = @current_account.users.find_by(import_id: agent.id).try(:id))
          FsLogger.import("Agent group creation skipped due to absence of User with import-id: #{agent.id}")
          next
        end
      end
    end
    next if user_id.blank?
    @current_context.agent_groups.create(user_id: user_id, group_id: group.id) if @current_account.agent_groups.find_by(user_id: user_id, group_id: group.id).blank?
  end

#return group id in the form freshdesk id, freshservice id
BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), 'completed_groups')
return [group_prop.import_id, group.id]

end

end
