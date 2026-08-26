class Helpdesk::Ticket
  module Permissions
  extend ActiveSupport::Concern

  included do
  ############# Do not use these methods as these will be deprecated after ESM migration #################
  scope :assigned_tickets_permission , lambda { |user,ids|
    select("helpdesk_tickets.display_id")
    .where(["helpdesk_tickets.responder_id = ? and helpdesk_tickets.display_id in (?) and (helpdesk_tickets.group_id is NULL or helpdesk_tickets.group_id in (?))", user.id, ids, user.agent_groups.pluck(:group_id)])
  }

   scope :group_tickets_permission , lambda { |user, ids, privilege = :manage_tickets|
    select("helpdesk_tickets.display_id")
    .where(["(helpdesk_tickets.group_id in (?) or ( helpdesk_tickets.group_id is NULL and helpdesk_tickets.responder_id = ?)) and helpdesk_tickets.display_id in (?)", user.privileged_groups(privilege), user.id, ids])
  }
  ############# Do not use these methods as these will be deprecated after ESM migration #################

  scope :scope_for_privilege, lambda { |user, privilege| where(agent_scope_permission(user, privilege)) if user.agent? }
  end

 class_methods do # Class Methods
   # used for ticket archival
   def permissible_query(user, workspace_id = nil)
     return [] unless user.agent?
     ::Workspace::PermissibleQuery::Tickets.build(user)
   end

  def permissible(user, workspace_id = nil)
    where(permissible_query(user, workspace_id))
  end

  def workspace_spec_scopes(privileged_workspaces)
    workspace_scopes = {all_tickets: [], group_tickets: [], assigned_tickets: []}
    privileged_workspaces.each do |workspace_id, workspace_privilege|
      # fetching the workspace which fall under each scope to form the query condition accordingly
      # {all_tickets: [w1, w2], group_tickets: [w3]}
      scope = workspace_privilege.find_ticket_scope
      workspace_scopes[scope] << workspace_id
    end
    workspace_scopes
  end

  def agent_permission(user)
    permission = user.agent.find_ticket_scope # feature check can be avoided if user.agent is sent as params for non ESM accounts
    permissible_ids(user, permission)
  end

  def agent_scope_permission(user, privilege = :manage_tickets)
   ::Workspace::PermissibleQuery::Tickets.build(user, privilege)
  end

  # def workspace_permissible_ids(user, permission, privilege = :manage_tickets, workspace_ids, privileged_workspaces)
  #   case permission
  #   when :all_tickets
  #     if Account.current.secret_groups_enabled?
  #       unaccessible_group_ids = user.unaccessible_group_ids_to_user
  #       return ["(helpdesk_tickets.workspace_id in (?))", workspace_ids] if unaccessible_group_ids.blank?
  #       ["(helpdesk_tickets.group_id is NULL OR helpdesk_tickets.group_id not in (?) AND helpdesk_tickets.workspace_id in (?))", unaccessible_group_ids, workspace_ids]
  #     else
  #       ["(helpdesk_tickets.workspace_id in (?))", workspace_ids]
  #     end
  #   when :group_tickets
  #     privileged_groups = []
  #     privileged_workspaces.slice(*workspace_ids).each do |workspace_id, workspace_privilege|
  #       privileged_groups += user.privileged_groups(privilege, workspace_privilege.privileges_adv, workspace_id)
  #     end
  #     ["(helpdesk_tickets.group_id in (?) OR ( helpdesk_tickets.group_id is NULL and helpdesk_tickets.responder_id = ?) AND helpdesk_tickets.workspace_id in (?))",
  #       privileged_groups.insert(0, 0), user.id, workspace_ids]
  #   when :assigned_tickets
  #     ["(helpdesk_tickets.responder_id =? and (helpdesk_tickets.group_id is NULL or helpdesk_tickets.group_id in (?)) AND helpdesk_tickets.workspace_id in (?))",
  #      user.id, user.agent_groups.where(workspace_id: workspace_ids).pluck(:group_id).insert(0, 0), workspace_ids]
  #   end
  # end

  def permissible_ids(user, permission, privilege = :manage_tickets)
    case permission
    when :all_tickets, :all
      #  Need to add restricted workspace conditions here for ESM accounts
      if Account.current.secret_groups_enabled?
        unaccessible_group_ids = user.unaccessible_group_ids_to_user
        return [] if unaccessible_group_ids.blank?
        ["helpdesk_tickets.group_id is NULL OR helpdesk_tickets.group_id not in (?)", unaccessible_group_ids]
      else
        []
      end
    when :group_tickets, :group, :spec_group
      ["helpdesk_tickets.group_id in (?) OR ( helpdesk_tickets.group_id is NULL and helpdesk_tickets.responder_id = ?)",
        user.privileged_groups(privilege).insert(0, 0), user.id]
    when :assigned_tickets, :assigned
      ["helpdesk_tickets.responder_id =? and (helpdesk_tickets.group_id is NULL or helpdesk_tickets.group_id in (?))", user.id, user.agent_groups.pluck(:group_id).insert(0, 0)]
    end
  end

  def global_permissible(privileged_workspace_ids)
    privileged_workspace_ids&.include?(Account.current.global_workspace_from_cache.display_id)
  end
end

   def agent_permission_condition user
    query = ::Workspace::PermissibleQuery::Tickets.build(user)
    return "AND" + query
  end

  # To check if this is an unused method
  def get_default_filter_permissible_conditions user
    
     permissions = {:all_tickets => "" , 
                   :group_tickets => " [{\"condition\": \"responder_id\", \"operator\": \"is_in\", 
                   \"value\": \"#{user.id}\"}, {\"condition\": \"group_id\", \"operator\": \"is_in\", 
                   \"value\": \"#{user.privileged_groups(:manage_tickets).insert(0, 0)}\"}] " ,
                   :assigned_tickets => "[{\"condition\": \"responder_id\", \"operator\": \"is_in\", 
                   \"value\": \"#{user.id}\"}]"}
                  
    return permissions[user.agent.find_ticket_scope]
  end

  def accessible_in_helpdesk?(user)
    user.agent? && user.privilege?(:manage_tickets) && user.has_ticket_permission?(self)
  end

  def restricted_in_helpdesk?(user)
    agent_as_requester?(user.id) && !accessible_in_helpdesk?(user)
  end

  def user_can_access_ticket?(user)
    requester_id == User.current.id || accessible_in_helpdesk?(user)
  end

  def sharer_access?(user)
    sharer_subscriptions.exists?(user: user)
  end
  end
end
