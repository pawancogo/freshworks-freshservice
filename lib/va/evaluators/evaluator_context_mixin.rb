# frozen_string_literal: true

module Va
  module Evaluators
    # Mixin to provide common initializer and context for evaluator classes
    # that don't inherit from ObjectEvaluatorBase
    module EvaluatorContextMixin
      # Initialize the evaluator with common context
      # @param flow_root [Object] The flow root
      # @param workflow [Object] The workflow
      # @param evaluate_on [Object] The evaluation context
      # @param doer [Object] The doer
      # @param execution_job_id [String] The execution job id
      # @param original_evaluate_on [Object] The original evaluation context
      def initialize(flow_root = nil, workflow = nil, evaluate_on = nil, doer = nil, execution_job_id = nil, original_evaluate_on = nil)
        @flow_root = flow_root
        @workflow = workflow
        @evaluate_on = evaluate_on
        @doer = doer
        @execution_job_id = execution_job_id
        @original_evaluate_on = original_evaluate_on
      end

      # Accessor for the evaluation context
      attr_reader :evaluate_on, :doer, :execution_job_id, :flow_root, :workflow, :original_evaluate_on
    end
  end
end
