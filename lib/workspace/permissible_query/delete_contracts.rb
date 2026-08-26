# frozen_string_literal: true
class Workspace::PermissibleQuery::DeleteContracts < Workspace::PermissibleQuery::Contracts

  def initialize(user)
    @user = user
    @module_name = 'contract'
    @privilege = :delete_contracts
  end

  def self.build(user)
    new(user).build
  end

  private

  def group_condition(ws_ids, gp_ids)
    query = '((group_id IN (?) OR cmdb_contract_renewals.requester_id = ?) AND cmdb_contracts.workspace_id IN (?))'
    [query, gp_ids, @user.id, ws_ids]
  end

  def assigned_condition(ws_ids)
    query = '(cmdb_contract_renewals.requester_id = ? AND cmdb_contracts.workspace_id IN (?))'
    [query, @user.id, ws_ids]
  end
end
