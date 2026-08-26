# frozen_string_literal: true
class WorkflowEventsBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    excludes :created_at, :updated_at, :account_id
    fields :label, :wf_node, :workflow_id, :workspace_id
  end

  view :central_skeleton do
    fields :filter_data, :workflow_position, :workflow_status, :asset_type_id, :task_parent_id
  end

  view :config_export do
  	fields :wf_node, :label, :data, :additional_config
  	field(:flow) { |wf| wf.flow.to_yaml }
    association :nodes, name: :nodes, blueprint: WorkflowNodesBlueprint, view: :config_export
  end
end
