# frozen_string_literal: true
class Workspace
  module PermissibleQuery
    class Pcr < Workspace::PermissibleQuery::Base
  def initialize(user, module_name, privilege)
    super
    @table_name = 'itil_' + @module_name.pluralize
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
    query = "(#{@table_name}.workspace_id in (?))"
    [query, ws_ids]
  end

  def group_condition(ws_ids, gp_ids)
    query = "((#{@table_name}.group_id in (?) OR #{@table_name}.owner_id = ? OR #{@table_name}.requester_id = ?) AND #{@table_name}.workspace_id IN (?))"
    [query, gp_ids, @user.id, @user.id, ws_ids]
  end

  def assigned_condition(ws_ids)
    query = "(#{@table_name}.owner_id = ? AND #{@table_name}.workspace_id IN (?))"
    [query, @user.id, ws_ids]
  end
    end
  end
end
