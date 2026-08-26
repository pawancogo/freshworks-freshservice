# frozen_string_literal: true
class Workspace::PermissibleQuery::Tasks < Workspace::PermissibleQuery::Base
  # example non global query conditions
  # ((helpdesk_tickets.workspace_id in (1)) OR -----> Global scope
  # (helpdesk_tickets.group_id in (0,1,2) OR ( helpdesk_tickets.group_id is NULL and helpdesk_tickets.responder_id = 11) AND helpdesk_tickets.workspace_id in (2)) OR  -----> Group scope
  # (helpdesk_tickets.responder_id =11 and (helpdesk_tickets.group_id is NULL or helpdesk_tickets.group_id in (0)) AND helpdesk_tickets.workspace_id in (3))) -----> restricted scope

  def initialize(user, mod, privilege)
    super(user, mod, privilege)
  end

  def self.build(user, mod, privilege)
    new(user, mod, privilege).build
  end

  def build
    initialize_query
    ws_gp_by_scp = workspaces_groups_by_scope
    ws_gp_by_scp.each do |scp, scpd|
      next if scpd[:ws].blank?

      scp_cond =
        case scp
        when /all/ then account_condition(scpd[:ws], @module_name)
        when /group/ then group_condition(scpd[:ws], scpd[:gp], @module_name)
        when /assigned/ then assigned_condition(scpd[:ws], @module_name)
        when nil then nil_scope_condition(scpd[:ws])
        end

      accumulate_query(scp_cond)
    end
    returnable_query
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
    @query.join(' OR ')
  end

  def account_condition(ws_ids, mod)
    return ["(#{mod}.workspace_id in (?))", ws_ids] unless mod == :ticket && Account.current.secret_groups_enabled?
    unaccessible_group_ids = @user.unaccessible_group_ids_to_user
    return ["(#{mod}.workspace_id in (?))", ws_ids] if unaccessible_group_ids.blank?
    ["((#{mod}.group_id is NULL OR #{mod}.group_id not in (?) OR
      #{mod}.group_id not in (?)) AND #{mod}.workspace_id in (?))", unaccessible_group_ids, unaccessible_group_ids, workspace_ids]
  end

  def group_condition(ws_ids, gp_ids, mod)
    responder_id = (mod == "helpdesk_tickets" || mod == "ticket_archived_data") ? "responder_id" : "#{mod}.owner_id"
    return ["(#{mod}.group_id in (?) OR ( #{mod}.group_id is NULL and #{responder_id} = ?) AND #{mod}.workspace_id in (?))", gp_ids, @user.id, ws_ids]
  end

  def assigned_condition(ws_ids, mod)
    responder_id = (mod == "helpdesk_tickets" || mod == "ticket_archived_data") ? "responder_id" : "#{mod}.owner_id"
    ["(#{responder_id} =? and (#{mod}.group_id is NULL or #{mod}.group_id in (?)) AND #{mod}.workspace_id in (?))",
       @user.id, @user.agent_groups.where(workspace_id: ws_ids).pluck(:group_id).insert(0, 0), ws_ids]
  end
end
