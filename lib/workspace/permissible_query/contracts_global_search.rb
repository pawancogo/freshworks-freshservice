# frozen_string_literal: true
class Workspace::PermissibleQuery::ContractsGlobalSearch < Workspace::PermissibleQuery::Base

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
    @query = nil
  end

  def accumulate_query(cond)
    @query ? @query.f_or(cond) : (@query = cond)
  end

  def returnable_query
    @query || Search::Fql.create_from_query('')
  end

  def account_condition(ws_ids)
    ws_fql(ws_ids).parenthesize
  end

  def group_condition(ws_ids, gp_ids)
    group_requester_fql(gp_ids).parenthesize.f_and(ws_fql(ws_ids)).parenthesize
  end

  def assigned_condition(ws_ids)
    requester_fql.f_and(ws_fql(ws_ids)).parenthesize
  end

  def group_requester_fql(gp_ids)
    gq = Search::Fql::GroupQuery.new(key: 'group_id', values: gp_ids).build_condition
    gq = Search::Fql.create_from_query(gq)
    gq.f_or(requester_fql)
  end

  def requester_fql
    Search::Fql.new('requester_id', @user.id)
  end

  def ws_fql(ws_ids)
    Search::Fql.new('workspace_id', ws_ids)
  end
end
