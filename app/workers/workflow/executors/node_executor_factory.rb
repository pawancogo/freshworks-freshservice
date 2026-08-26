# frozen_string_literal: true
module Workflow
  module Executors
    class NodeExecutorFactory
      EXECUTOR_MAP = {
        action: Executors::ActionExecutor,
        condition: Executors::ConditionExecutor,
        orchestration: Executors::OrchestrationExecutor,
        webrequest: Executors::WebRequestExecutor,
        timer: Executors::TimerExecutor,
        reader: Executors::ReaderExecutor,
        parser: Executors::ParserExecutor,
        expression: Executors::ExpressionExecutor
      }.freeze
      private_constant :EXECUTOR_MAP

      def self.get_executor(type)
        EXECUTOR_MAP[type.downcase.to_sym]
      end
    end
  end
end
