# frozen_string_literal: true
class Workspace::PermissibleQuery::AssetsGlobalSearch < Workspace::PermissibleQuery::Base

  def initialize(user, workspace_id = nil)
    super(user, :asset, :view_ci)
    @workspace_id = workspace_id
  end

  def self.build(user, workspace_id = nil)
    new(user, workspace_id).build
  end

  private

  attr_reader :workspace_id

  def workspaces_groups_by_scope
    workspaces = @user.privileged_workspaces_groups_by_scope(@module_name, @privilege)
    if workspace_id.present?
      workspaces.select! do |_scp, scp_opts|
        filtered_ws = scp_opts[:ws] & workspace_id
        scp_opts[:ws] = filtered_ws if filtered_ws.present?
      end
    end
    workspaces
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
    group_agent_fql(gp_ids).parenthesize.f_and(ws_fql(ws_ids)).parenthesize
  end

  def assigned_condition(ws_ids)
    agent_fql.f_and(ws_fql(ws_ids)).parenthesize
  end

  def group_agent_fql(gp_ids)
    gq = Search::Fql::GroupQuery.new(key: 'group_id', values: gp_ids).build_condition
    gq = Search::Fql.create_from_query(gq)
    gq.f_or(agent_fql)
  end

  def agent_fql
    Search::Fql.new('agent_id', @user.id)
  end

  def ws_fql(ws_ids)
    Search::Fql.new('workspace_id', ws_ids)
  end
end
