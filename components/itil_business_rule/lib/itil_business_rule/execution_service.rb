# frozen_string_literal: true
module ItilBusinessRule
  class ExecutionService
    attr_reader :context, :executor_class, :response_builder_class

    def initialize(context: {}, executor_class: ItilBusinessRule::Executor::Base, response_builder_class: ItilBusinessRuleCore::ValidationResult)
      @context = context
      @executor_class = executor_class
      @response_builder_class = response_builder_class
    end

    def execute(pre_processor_result = {})
      response = call_business_rules_executor(pre_processor_result) || {}
      handle_response(response)
    end

    private

    def call_business_rules_executor(pre_processor_result)
      @saved_entity = Hash(pre_processor_result.response[:saved_entity])
      @modified_entity = Hash(pre_processor_result.response[:modified_entity])
      @meta_info = Hash(pre_processor_result.response[:meta_info])
      executor_service.execute
    end

    def handle_response(response)
      response_builder_class.new(
        success: response[:errors].blank?,
        response: response.except(:errors),
        errors: response[:errors],
        private_api: context[:private_api]
      )
    end

    def executor_service
      executor_class.new(
        @modified_entity,
        @saved_entity,
        @meta_info,
        rule_filter,
        executor_options
      )
    end

    def rule_filter
      @rule_filter ||= context[:rule_filter]
    end

    def executor_options
      {
        form_type: rule_filter[:form_type],
        current_action: context[:action],
        br_action_explicit_verify: context[:br_action_explicit_verify],
        explicit_br_actions: context[:explicit_br_actions]
      }
    end
  end
end
