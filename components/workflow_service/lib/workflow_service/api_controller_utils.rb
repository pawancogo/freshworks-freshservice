# frozen_string_literal: true
module WorkflowService
  module ApiControllerUtils
    # todo: batch the iteration of nodes and move to worker based on the count of nodes in the workflow
    def build_clone_workflow(workflow, args = {})
      cloned_workflow = scoper.build({
                                       name: args[:name],
                                       description: args[:description],
                                       additional_config: workflow.additional_config,
                                       workflow_type: workflow.workflow_type
                                     })
      cloned_workflow.additional_config[:asset_type_id] = args[:asset_type_id].to_i if args[:asset_type_id].present? && cloned_workflow.configitem? && workflow.additional_config[:asset_type_id] == Admin::WorkflowsHelper::ALL_ASSETS_ID
      workflow.events.includes(:nodes).each do |event|
        cloned_event = cloned_workflow.events.build(event.attributes.slice('wf_node', 'data', 'flow', 'label', 'workspace_id'))
        cloned_event.additional_config = event.additional_config
        event.nodes.each do |node|
          cloned_node = cloned_event.nodes.build(node.attributes.slice("wf_node", "data", "label"))
          cloned_node.additional_config = node.additional_config
        end
      end
      cloned_workflow
    end

    def workflow_exists?(name)
      Workspace.current.ws_all_workflows.find_by(name: name).present?
    end
  end
end
