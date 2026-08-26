# frozen_string_literal: true

module ExportHelper
  # Common method to handle export functionality
  def export_common(params, worker_class, additional_options = {})
    portal_url ||= WorkspaceStrategies::Helpers::Portal.fetch('host') || (main_portal? ? current_account.host : current_portal.portal_url)
    worker_args = { csv_hash: params[:export_fields].merge(params[:custom_fields]).to_h.invert, portal_url: portal_url, data_hash: params[:data_hash] }.merge(additional_options)
    SidekiqWorker.enqueue(worker_class, worker_args)
    { message: 'success' }.to_json
  end

  def export_permitted_keys(allowed_fields)
    [:format, :filter, :data_hash, { export_fields: allowed_fields, custom_fields: allowed_fields }]
  end

  def permit_export_params(params, allowed_fields)
    params.permit(*export_permitted_keys(allowed_fields))
  end

  # Updates query based on workspace scope and workspace IDs
  def self.update_query_for_workspace_scope(query, data_hash, association)
    workspace_scope = data_hash.find { |h| h['condition'] == 'workspace_state' }&.dig('value')
    workspace_ids = data_hash.find { |h| h['condition'] == 'workspace_ids' }&.dig('value') || []
    query = query.joins(association).where('workspaces.state = ?', Workspace::ACTIVE_STATE) if workspace_scope == Workspace::ACTIVE_STATE
    query = query.joins(association).where('workspaces.display_id IN (?)', workspace_ids) if workspace_ids.present?
    query = WorkspaceStrategies::Helpers::ExportCommonMethods.fetch('no_archived_ws_query', query, association) if data_hash.blank?
    query
  end
end
