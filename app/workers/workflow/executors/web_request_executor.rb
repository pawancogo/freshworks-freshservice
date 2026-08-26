# frozen_string_literal: true
module Workflow
  module Executors
    class WebRequestExecutor < BaseExecutor
      include Va::WebrequestNode
      def execute_child_call
        eval_node
        [evaluate_on, next_node]
      end

      private

      def eval_node
        eval_webrequest(node, evaluate_on)
      end
    end
  end
end
