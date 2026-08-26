# frozen_string_literal: true
module Workflow
  module Executors
    class ExpressionExecutor < BaseExecutor
      include Va::ExpressionNode
      def execute_child_call
        eval_node
        [evaluate_on, next_node]
      end

      def condition_node_eval
        eval_node
      end

      private

      def eval_node
        eval_expression(node, evaluate_on)
      end
    end
  end
end
