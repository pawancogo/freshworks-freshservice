# frozen_string_literal: true
module Workflow
  module Executors
    class TimerExecutor < BaseExecutor
      include Va::TimerNode
      def execute_child_call
        eval_node
        [evaluate_on, next_node]
      end

      private

      def eval_node
        eval_timer(node, evaluate_on)
      end
    end
  end
end
