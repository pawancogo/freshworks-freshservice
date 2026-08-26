# frozen_string_literal: true

# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Workspace::PermissibleQuery::RequestedDocumentsGlobalSearch < Workspace::PermissibleQuery::Base
  def initialize(user)
    @privilege = :view_requested_document
    @restricted_privilege = :view_requested_document_restricted
    super(user, :requested_document, @privilege)
  end

  def self.build(user)
    new(user).build
  end

  def build
    super
    add_restricted_condition
    add_requester_access(@user.privileged_workspace_from_cache[@privilege] || [])
    @query
  end

  private

  def add_restricted_condition
    restricted_priv_ws = @user.privileged_workspace_from_cache[@restricted_privilege] || []
    priv_ws = @user.privileged_workspace_from_cache[@privilege] || []

    return if (priv_ws - restricted_priv_ws).blank?

    condition = ws_fql(priv_ws).f_and(Search::Fql.create_from_query('restricted: false')).parenthesize
    condition = ws_fql(restricted_priv_ws).f_or(condition).parenthesize if restricted_priv_ws.present?
    @query.parenthesize.f_and(condition).parenthesize
  end

  def add_requester_access(priv_ws)
    return if priv_ws.blank?

    requester_fql = requested_for_restricted_docs_fql.f_and(ws_fql(priv_ws)).parenthesize
    @query = @query ? requester_fql.f_or(@query).parenthesize : requester_fql
  end

  def requested_for_restricted_docs_fql
    Search::Fql.new('user_id', @user.id)
  end

  def workspaces_groups_by_scope
    @user.privileged_workspaces_groups_by_scope(@module_name, @privilege)
  end

  def initialize_query
    @query = nil
  end

  def accumulate_query(query)
    @query ? @query.f_or(query) : (@query = query)
  end

  def returnable_query
    @query
  end

  def account_condition(ws_ids)
    ws_fql(ws_ids).parenthesize
  end

  def group_condition(ws_ids, gp_ids)
    group_owner_fql(gp_ids).parenthesize.f_and(ws_fql(ws_ids)).parenthesize
  end

  def assigned_condition(ws_ids)
    owner_fql.f_and(ws_fql(ws_ids)).parenthesize
  end

  def group_owner_fql(gp_ids)
    gq = Search::Fql::GroupQuery.new(key: 'group_id', values: gp_ids).build_condition
    gq = Search::Fql.create_from_query(gq)
    gq.f_or(owner_fql)
  end

  def owner_fql
    Search::Fql.new('owner_id', @user.id)
  end

  def ws_fql(ws_ids)
    Search::Fql.new('workspace_id', ws_ids)
  end
end
# rubocop:enable Style/ClassAndModuleChildren, Cop/CopDisableFinder
