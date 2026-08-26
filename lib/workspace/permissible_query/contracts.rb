# frozen_string_literal: true
class Workspace::PermissibleQuery::Contracts < Workspace::PermissibleQuery::Base
  # example non global query conditions
  # (
  #   (cmdb_contracts.workspace_id in (2,3)) OR
  #   ((group_id IN (1,2) OR cmdb_contract_renewals.requester_id = 3) AND history_type = 1 AND cmdb_contracts.workspace_id IN (4,5)) OR
  #   (cmdb_contract_renewals.requester_id = 3 AND cmdb_contracts.workspace_id IN (6,7))
  # )

  def initialize(user)
    super(user, :contract, :view_contracts)
  end

  def self.build(user)
    new(user).build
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

  def account_condition(ws_ids)
    query = '(cmdb_contracts.workspace_id in (?))'
    [query, ws_ids]
  end

  def group_condition(ws_ids, gp_ids)
    query = '((group_id IN (?) OR cmdb_contract_renewals.requester_id = ?) AND history_type = ? AND cmdb_contracts.workspace_id IN (?))'
    [query, gp_ids, @user.id, Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current], ws_ids]
  end

  def assigned_condition(ws_ids)
    query = '(cmdb_contract_renewals.requester_id = ? AND cmdb_contracts.workspace_id IN (?))'
    [query, @user.id, ws_ids]
  end
end
