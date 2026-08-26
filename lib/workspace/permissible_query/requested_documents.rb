# frozen_string_literal: true

# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Workspace::PermissibleQuery::RequestedDocuments < Workspace::PermissibleQuery::Base
  def initialize(user, privilege)
    super(user, :requested_document, privilege)
  end

  def self.build(user, privilege)
    new(user, privilege).build
  end

  def build
    super
    add_restricted_condition
    add_requester_access(@user.privileged_workspace_from_cache[@privilege] || [])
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
    @query.blank? ? '1 = 0' : @query.join(' OR ')
  end

  def account_condition(ws_ids)
    ["(catalog_requested_documents.workspace_id in (?))", ws_ids]
  end

  def group_condition(ws_ids, gp_ids)
    ["((catalog_requested_documents.group_id in (?) OR (catalog_requested_documents.group_id is NULL and catalog_requested_documents.owner_id = ?)) AND catalog_requested_documents.workspace_id in (?))",
      [0] + gp_ids, @user.id, ws_ids]
  end

  def assigned_condition(ws_ids)
    ["(catalog_requested_documents.owner_id = ? AND catalog_requested_documents.workspace_id in (?))",
      @user.id, ws_ids]
  end

  def add_restricted_condition
    restricted_ws = @user.privileged_workspace_from_cache["#{@privilege}_restricted".to_sym] || []
    ws = @user.privileged_workspace_from_cache[@privilege] || []

    return if (ws - restricted_ws).blank? && (restricted_ws - ws).blank?

    non_restricted_condition = "catalog_requested_documents.workspace_id IN (?) AND (catalog_requested_documents.restricted = FALSE)"

    if restricted_ws.present?
      restricted_condition = "catalog_requested_documents.workspace_id IN (?)"
      template_sql = "(#{restricted_condition}) OR (#{non_restricted_condition})"
      template_params = [restricted_ws, ws]
    else
      template_sql = non_restricted_condition
      template_params = [ws]
    end

    sanitized_condition = ActiveRecord::Base.send(:sanitize_sql_array, ["(#{template_sql})", *template_params])
    @query = @query.present? ? ["(#{@query.join(" OR ")}) AND #{sanitized_condition}"] : [sanitized_condition]
  end

  def add_requester_access(priv_ws)
    return if priv_ws.blank?

    requester_sql = ActiveRecord::Base.send(
      :sanitize_sql_array,
      ["(catalog_requested_documents.user_id = ? AND catalog_requested_documents.workspace_id IN (?))", @user.id, priv_ws]
    )
    current_query = @query.join(' OR ')
    @query = current_query.present? ? ["(#{requester_sql} OR #{current_query})"] : [requester_sql]
  end
end
# rubocop:enable Style/ClassAndModuleChildren, Cop/CopDisableFinder
