# frozen_string_literal: true
module Workspace::WsFormFieldHelper
  def self.create_workspace_field_mapping(field)
    mapping_klass = field.ws_field_mappings.model
    Account.current.workspaces_from_cache.each do |workspace|
      ws_mapping_attr = {
        field_id: field.id,
        position: mapping_klass.where(account_id: Account.current.id, workspace_id: workspace.display_id).maximum(:position).to_i + 1,
        workspace_id: workspace.display_id
      }
      mapping_klass.create!(ws_mapping_attr) if mapping_klass.where(ws_mapping_attr.except(:position)).empty?
    end
  end
end
