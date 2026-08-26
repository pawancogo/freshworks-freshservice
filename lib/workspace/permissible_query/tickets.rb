# frozen_string_literal: true
class Workspace::PermissibleQuery::Tickets < Workspace::PermissibleQuery::Base
  # example non global query conditions
  # ((helpdesk_tickets.workspace_id in (1)) OR -----> Global scope
  # (helpdesk_tickets.group_id in (0,1,2) OR ( helpdesk_tickets.group_id is NULL and helpdesk_tickets.responder_id = 11) AND helpdesk_tickets.workspace_id in (2)) OR  -----> Group scope
  # (helpdesk_tickets.responder_id =11 and (helpdesk_tickets.group_id is NULL or helpdesk_tickets.group_id in (0)) AND helpdesk_tickets.workspace_id in (3))) -----> restricted scope

  def initialize(user, privilege)
    super(user, :ticket, privilege)
  end

  def self.build(user, privilege = :manage_tickets)
    new(user, privilege).build
  end

  private

  def workspaces_groups_by_scope
    @user.privileged_workspaces_groups_by_scope(@module_name, @privilege)
  end

  def initialize_query
    @query = []
  end

  def accumulate_query(cond)
    @query.push(ActiveRecord::Base.send(:sanitize_sql_array, cond))
  end

  def returnable_query
    @query.blank? ? '1 = 0' : @query.join(' OR ')
  end

  def account_condition(ws_ids)
    return ["(helpdesk_tickets.workspace_id in (?))", ws_ids] unless Account.current.secret_groups_enabled?
    unaccessible_group_ids = @user.unaccessible_group_ids_to_user
    return ["(helpdesk_tickets.workspace_id in (?))", ws_ids] if unaccessible_group_ids.blank?
    ["((helpdesk_tickets.group_id is NULL OR helpdesk_tickets.group_id not in (?)) AND helpdesk_tickets.workspace_id in (?))", unaccessible_group_ids, ws_ids]
  end

  def group_condition(ws_ids, gp_ids)
    return WorkspaceStrategies::Helpers::Ticket.fetch(:permissible_query_group_condition, ws_ids, gp_ids, @user)
  end

  def assigned_condition(ws_ids)
    return WorkspaceStrategies::Helpers::Ticket.fetch(:permissible_query_assigned_condition, ws_ids, @user)
  end
end
