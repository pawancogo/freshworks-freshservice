# frozen_string_literal: true
module Workflow
  module Factories
    class ContextManagerFactory
      CONTEXT_MANAGER_MAP = {
        3 => Workflow::ContextManagers::SubflowContextManager,
        4 => Workflow::ContextManagers::LoopContextManager
      }.freeze

      def self.create(flow_root:, workflow:, evaluate_on:, execution_job_id: nil)
        if workflow.subflow?
          Workflow::ContextManagers::SubflowContextManager.new(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on, execution_job_id: execution_job_id)
        else
          Workflow::ContextManagers::WorkflowContextManager.new(flow_root: flow_root, workflow: workflow, evaluate_on: evaluate_on)
        end
      end

      def self.get_manager(type)
        CONTEXT_MANAGER_MAP[type] || Workflow::ContextManagers::WorkflowContextManager
      end
    end
  end
end
