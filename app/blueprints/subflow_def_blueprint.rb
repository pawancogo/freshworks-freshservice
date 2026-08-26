# frozen_string_literal: true
class SubflowDefBlueprint < ApplicationBlueprint
  view :config_export do
    fields :wf_node, :input_data, :output_data, :loop_data
    field(:flow) { |wf| wf.flow.to_yaml }
    association :nodes, name: :nodes, blueprint: WorkflowNodesBlueprint, view: :config_export
  end

  view :associated_skeleton do
    excludes :created_at, :updated_at, :account_id
    fields :wf_node, :workflow_id, :input_data, :output_data, :loop_data
  end
end
