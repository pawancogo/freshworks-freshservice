# frozen_string_literal: true
class WorkflowNodesBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    excludes :created_at, :updated_at, :account_id
    fields  :label, :wf_node, :wf_event_id, :additional_config
    field :workspace_id do |obj|
      if Account.current&.er_wf_node_ws_display_id?
        obj.workspace.display_id
      else
        obj.workspace.id
      end
    end
  end

  view :config_export do
    fields :label, :wf_node, :data, :additional_config

    field :subflow,
      if: ->(obj, _) {
        Workflow::WORKFLOW_CONSTANTS[:subflow].include?(obj.wf_node)
      } do |obj|
      {
        id: obj.node_mapping.subflow_id,
        configuration_name: "#{obj.workflow.module_type.capitalize}SubflowConfiguration"
      }
    end

    field :loop_block,
      if: ->(obj, _) {
        Workflow::WORKFLOW_CONSTANTS[:loop_block].include?(obj.wf_node)
      } do |obj|
      loop_data = obj.node_mapping.workflow.subflow_defs.first[:loop_data].with_indifferent_access rescue nil
      loop_parent_type = loop_data[:parent_type] if loop_data.present?
      loop_workflow = obj.account.workflows.find_by(id: obj.node_mapping.subflow_id)
      loop_evaluate_on_co_type = nil
      loop_evaluate_on_co_id = nil
      reader_node = nil
      if loop_parent_type.present? && loop_parent_type.eql?('reader')
        reader_node = obj.workflow.nodes.find_by(wf_node: loop_data[:evaluate_on]) rescue nil
        loop_evaluate_on_co_type = reader_node.data[:evaluate_type] if reader_node.present?
        loop_evaluate_on_co_id = Itil::BusinessObject.find_by(id: reader_node.data[:evaluate_on])&.api_name if reader_node.present? && loop_evaluate_on_co_type.present? && loop_evaluate_on_co_type.to_s.eql?('custom_objects')
        redis_key = "workflow_loop_context:#{loop_workflow.name}"
        BaseRedis.save_full_hash_in_key(redis_key, {
          'loop_evaluate_on_co_type' => loop_evaluate_on_co_type.to_s,
          'loop_evaluate_on_co_id' => loop_evaluate_on_co_id.to_s
        })
      end
      Rails.logger.info "WorkflowNodesBlueprint: loop_block processing - loop_data: #{loop_data.inspect}, loop_parent_type: #{loop_parent_type}, loop_workflow: #{loop_workflow&.id}, reader_node: #{reader_node&.id}, loop_evaluate_on_co_type: #{loop_evaluate_on_co_type}, loop_evaluate_on_co_id: #{loop_evaluate_on_co_id}"
      {
        id: loop_workflow.id,
        wf_node: obj.wf_node,
        loop_hash: WorkflowBlueprint.render_as_hash(loop_workflow, view: :config_export)
      }
    end
  end
end
