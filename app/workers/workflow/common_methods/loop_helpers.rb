# frozen_string_literal: true
module Workflow
  module CommonMethods
    module LoopHelpers
      def fetch_subflow_def(evaluate_on)
        loop_node_id = evaluate_on.instance_variable_get(:@loop_node_id)
        node_obj = Workflow::WorkflowNode.find_by(id: loop_node_id, account_id: Account.current.id)
        mapping = Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, wf_node_id: loop_node_id)
        @subflow = mapping.workflow
        [@subflow.subflow_defs.first, node_obj]
      end
    end
  end
end
