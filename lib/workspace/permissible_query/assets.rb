# frozen_string_literal: true
class Workspace::PermissibleQuery::Assets < Workspace::PermissibleQuery::Base
  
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
    query = '(cmdb_config_items.workspace_id in (?))'
    [query, ws_ids]
  end

  def group_condition(ws_ids, gp_ids)
    query = "((cmdb_config_items.group_id in (?) OR agent_id = ?) AND cmdb_config_items.workspace_id IN (?))"
    [query, gp_ids, @user.id, ws_ids]
  end

  def assigned_condition(ws_ids)
    query = "(cmdb_config_items.agent_id = ? AND cmdb_config_items.workspace_id IN (?))"
    [query, @user.id, ws_ids]
  end

  def nil_scope_condition(ws_ids)
  end
end
