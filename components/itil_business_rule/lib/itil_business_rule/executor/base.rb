# frozen_string_literal: true
module ItilBusinessRule
  module Executor
    class Base
      attr_reader :field_hash

      def initialize(current_entity, saved_entity, meta_info, rule_filter, options = {})
        @current_entity = current_entity
        @saved_entity = saved_entity
        @field_hash = meta_info
        @rule_filter = rule_filter
        @priv_api_v2_errors = {}
        @options = options
        @required_field_states = {}
        RequestStore.store[:current_entity] = saved_entity
        setup_move_workspace_filter
      end

      def execute
        # return when no backend business rules are configured
        return if rules.empty?
        pre_process
        process_rules
        validate
      end

      private

      def setup_move_workspace_filter
        return unless ::Itil::ApiProblemConstants::MOVE_WS_ACTIONS.include?(@options[:current_action])

        RequestStore.store[:default_entity] = @saved_entity
      end

      def pre_process
        return unless @options[:form_type] == :edit_form
        return unless ::Itil::ApiProblemConstants::MOVE_WS_ACTIONS.include?(@options[:current_action])

        RequestStore.store[:entity_to_move] = @current_entity
      end

      def process_rules
        rule_processor.run_rules(rules)
      end

      def validate
        action_evaluator.execute
      end

      def rules
        @rules ||= fetch_rules
      end

      def rule_processor
        @rule_processor ||= create_rule_processor
      end

      def action_evaluator
        @action_evaluator ||= create_action_evaluator
      end

      # Can be overridden by child classes if module-specific behavior is needed
      def create_rule_processor
        ItilBusinessRule::Executor::ConditionEvaluator::Base.new(
          @current_entity,
          @required_field_states,
          @field_hash[:user],
          @options
        )
      end

      # Can be overridden by child classes if module-specific behavior is needed
      def create_action_evaluator
        ItilBusinessRule::Executor::ActionEvaluator::Base.new(
          @saved_entity,
          @current_entity,
          merged_field_state,
          @options
        )
      end

      def merged_field_state
        @required_field_states.each do |field_name, value|
          value.merge!(@field_hash[module_type][field_name]) if @field_hash.dig(module_type, field_name)
        end
        @required_field_states
      end

      def fetch_rules
        business_rules = ::ItilBusinessRule::Services::BusinessRulesFinder.new.fetch_rules(@rule_filter)
        rules_array = construct_rules_list(business_rules)
        ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor.new(rules_list: rules_array, ctx: :executor).process_rules
      end

      def module_type
        @rule_filter[:module_type]
      end

      def construct_rules_list(result)
        rules_array = []
        ordered_result = Workspace.ws_execution_rules_order(result, workspace_id: :asc, position: :asc)
        ordered_result.each do |br|
          rule = {
            id: br.id,
            actor: ItilBusinessRule::Constants::USER_TYPE.key(br.user_type),
            page: ItilBusinessRule::Constants::FORM_TYPE.key(br.form_type),
            condition: br.condition_data,
            action: br.action_data,
            reverse: br.reversible?,
            validation: br.validation?
          }
          rules_array << rule
        end
        rules_array
      end
    end
  end
end
