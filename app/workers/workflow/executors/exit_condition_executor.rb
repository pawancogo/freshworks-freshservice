# frozen_string_literal: true
module Workflow
  module Executors
    class ExitConditionExecutor < ConditionExecutor
      include Va::ExpressionNode

      attr_reader :evaluate_on, :workflow, :subflow_def, :context_manager, :condition_obj, :execution_job_id

      delegate :workflow_id, :id, to: :flow_root

      def initialize(options = {})
        @evaluate_on = options[:evaluate_on]
        @workflow = options[:workflow]
        @context_manager = options[:context_manager]
        @subflow_def = options[:subflow_def]
        @execution_job_id = options[:execution_job_id]
        @condition_obj = @subflow_def.loop_data.with_indifferent_access.dig('condition', 'data')&.symbolize_keys
      end

      def evaluate
        if condition_obj&.dig(:exp).present?
          is_a_match = eval_expression(subflow_def, evaluate_on)
        else
          context_manager.load_loop_context
          set_active_context
          resolve_rhs_placeholder_value(condition_obj, evaluate_on)
          is_a_match = matches?(evaluate_on)
        end
        ::Utils::TaggedLogger.info("message = Condition Evaluation | isMatched = #{is_a_match}", self.class.name, execution_job_id, sout: 1 )
        is_a_match
      ensure
        evaluate_on.remove_instance_variable(:@active_context_selector) if evaluate_on.instance_variable_defined?(:@active_context_selector)
      end

      private

      def matches?(evaluate_on)
        raise TypeError unless condition_obj.is_a?(Hash)
        match_type = RuleEngine::NestedCondition::ANY if condition_obj.key?(RuleEngine::NestedCondition::ANY)
        match_type ||= RuleEngine::NestedCondition::ALL
        RuleEngine::NestedCondition.new(evaluate_on, match_type).process_block(condition_obj[match_type])
      end

      def extract_condition_list(condition_obj)
        return if condition_obj.nil?
        condition_obj[:any] || condition_obj[:all]
      end
    end
  end
end
