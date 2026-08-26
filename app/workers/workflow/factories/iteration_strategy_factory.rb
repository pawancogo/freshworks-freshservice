# frozen_string_literal: true

module Workflow
  module Factories
    # == Workflow::Factories::IterationStrategyFactory
    #
    # Factory class for selecting the appropriate iteration strategy orchestrator based on type.
    #
    # === Purpose
    # Provides a single entry point to get the correct orchestrator class for a given iteration strategy type.
    #
    # === Usage
    #   orchestrator_class = Workflow::Factories::IterationStrategyFactory.get_executor(:for_each)
    #   orchestrator = orchestrator_class.new(
    #     flow_root: flow_root,
    #     workflow: workflow,
    #     evaluate_on: evaluate_on,
    #     doer: doer,
    #     execution_job_id: execution_job_id,
    #     collection: [1, 2, 3, 4, 5]
    #   )
    #   orchestrator.execute
    #
    # === Supported Types
    #   :for_each, :do_while
    class IterationStrategyFactory
      def self.get_executor(type)
        case type
        when :for_each
          Workflow::IterationStrategies::ForEach
        when :do_while
          Workflow::IterationStrategies::DoWhile
        else
          raise ArgumentError, "Unknown iteration strategy type: #{type}"
        end
      end
    end
  end
end
