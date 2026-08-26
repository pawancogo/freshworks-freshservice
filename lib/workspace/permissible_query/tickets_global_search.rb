# frozen_string_literal: true
class Workspace::PermissibleQuery::TicketsGlobalSearch < Workspace::PermissibleQuery::Base
  def initialize(user, privilege, workspace_ids:)
    super(user, :ticket, privilege)
    @workspace_ids = workspace_ids
  end

  def self.build(user, privilege = :manage_tickets, workspace_ids: nil)
    new(user, privilege, workspace_ids: workspace_ids).build
  end

  private

  attr_reader :workspace_ids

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
    if @user.account.secret_groups_enabled?
      accessible_group_ids = (@user.account.groups_from_cache.map(&:id) - @user.unaccessible_group_ids_to_user).insert(0, 0)
      res_group_fql(accessible_group_ids).parenthesize.f_and(ws_fql(ws_ids)).parenthesize
    else
      Search::Fql.create_from_query(ws_fql(ws_ids)).parenthesize
    end
  end

  def group_condition(ws_ids, gp_ids)
    group_responder_fql(gp_ids).parenthesize.f_and(ws_fql(ws_ids)).parenthesize
  end

  def assigned_condition(ws_ids)
    responder_fql.f_and(ws_fql(ws_ids)).parenthesize
  end

  def group_responder_fql(gp_ids)
    gp_ids = gp_ids.reject { |element| element == 0 }
    gq = Search::Fql::GroupQuery.new(key: 'group_id', values: gp_ids).build_condition
    gq = Search::Fql.create_from_query(gq)
    gq.f_or(Search::Fql.new('responder_id', @user.id).f_and(Search::Fql.new('group_id', 0)).parenthesize)
  end

  def responder_fql
    Search::Fql.new('responder_id', @user.id)
  end

  def ws_fql(ws_ids)
    filtered_ws_ids = workspace_ids.present? ? (ws_ids & workspace_ids) : ws_ids
    if filtered_ws_ids.empty?
      values = ws_ids
    else
      values = filtered_ws_ids
    end
    Search::Fql::GenericQuery.new(
      key: 'workspace_id',
      values: values,
      all_ids: Account.current.workspaces_from_cache.map(&:display_id)
    ).build_condition
  end

  def res_group_fql(gp_ids)
    gq = Search::Fql::GroupQuery.new(key: 'group_id', values: gp_ids).build_condition
    Search::Fql.create_from_query(gq)
  end
end
