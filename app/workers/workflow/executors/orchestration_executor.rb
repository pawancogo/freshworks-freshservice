# frozen_string_literal: true
module Workflow
  module Executors
    class OrchestrationExecutor < BaseExecutor
      include Va::OrchestrationNode
      def execute_child_call
        eval_node
        [evaluate_on, next_node]
      end

      private

      def eval_node
        eval_orchestration(node, evaluate_on)
      end
    end
  end
end
