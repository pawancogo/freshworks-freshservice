# frozen_string_literal: true
class WorkflowBlueprint < ApplicationBlueprint
  view :private_api do
    include_view :associated_skeleton
    excludes :first_workflow, :parent_id
    fields :highlight_description, :highlight_name
    field(:has_v1_api) { |_obj| _obj.v1_api? }
    field(:schedule_data, if: -> (_field_name, _obj, _item) { _obj.scheduled? }) { |_obj| _obj.main_event.try(:schedule_data).try(:index_list_info) }
    field(:token) { |_obj| _obj.updated_at.to_i }
    field :task_parent, if: -> (_field_name, _obj, _item) { _obj.ittask? }
    field :asset_type, if: -> (_field_name, _obj, _item) { _obj.configitem? }
    association :child_workflow, blueprint: WorkflowBlueprint, view: :private_api
  end

  view :associated_skeleton do
    excludes :account_id
    fields :name, :description, :status, :position, :module_id, :parent_id, :module_type, :first_workflow, :last_updated_user_id, :workflow_type, :deleted, :workspace_id, :activated_at, :deactivated_at, :activated_by, :deactivated_by
  end

  view :referenced_workflows do
    fields :id, :name, :status, :module_id, :updated_at, :workspace_id
  end

  view :central_associations do
    association :workspace, blueprint: WorkspaceBlueprint, view: :workspace_association
  end

  view :im_config_export do
    fields :name, :description, :status, :module_id, :workflow_type, :position, :activated_at, :deactivated_at
    field(:additional_config) { |wf| wf.additional_config.to_yaml }
    field(:activated_by) { |wf| wf.last_activated_user&.api_name }
    field(:deactivated_by) { |wf| wf.last_deactivated_user&.api_name }
    transform WorkflowTransformer
    association :events, name: :events, blueprint: WorkflowEventsBlueprint, view: :config_export
    association :subflow_defs, name: :subflow_defs, blueprint: SubflowDefBlueprint, view: :config_export
  end

  view :config_export do
    include_view :im_config_export
    transform WorkflowTransformer
    association :child_workflow, blueprint: WorkflowBlueprint, view: :im_config_export
  end

  view :config_dependencies do
    field :dependencies do |workflow, _options|
      calculate_dependency(workflow)
    end
    transform InstanceManagement::DependencyTransformer
  end

  def self.dependency_hash(workflow)
    return {} if workflow.blank?
    model_hash = workflow.attributes
    model_hash[:additional_config] = workflow.additional_config.to_yaml
    event_hash = WorkflowEventsBlueprint.render_as_hash(workflow.events, view: :config_export)
    subflow_defs_hash = SubflowDefBlueprint.render_as_hash(workflow.subflow_defs, view: :config_export)
    model_hash.merge!({events: event_hash, subflow_defs: subflow_defs_hash})
    model_hash
  end

  def self.calculate_dependency(workflow)
    wf_dependencies = []
    wf_dependencies << WorkflowTransformer.new.transform_dependency(dependency_hash(workflow), workflow)
    wf_dependencies << WorkflowTransformer.new.transform_dependency(dependency_hash(workflow.child_workflow), workflow.child_workflow)
    wf_dependencies.flatten
  end
end
