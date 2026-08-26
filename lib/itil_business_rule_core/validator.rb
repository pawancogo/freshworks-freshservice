# frozen_string_literal: true

module ItilBusinessRuleCore
  class Validator
    attr_reader :context, :execution_service_class, :preprocessor_class, :rules_checker, :response_builder_class

    def initialize(context:,
                   preprocessor_class:,
                   execution_service_class: ::ItilBusinessRule::ExecutionService,
                   response_builder_class: ::ItilBusinessRuleCore::ValidationResult,
                   rules_checker: ::ItilBusinessRule::Services::BusinessRulesFinder)
      @context = context
      @execution_service_class = execution_service_class
      @preprocessor_class = preprocessor_class
      @response_builder_class = response_builder_class
      @rules_checker = rules_checker
    end

    def validate
      return success_result unless rules_present?

      pre_processed_data = pre_process_data
      return pre_processed_data if pre_processed_data.response.blank?

      execute_business_rules(pre_processed_data)
    end

    private

    def rules_present?
      rules_checker.new.rules_exist?(rule_filter)
    end

    def pre_process_data
      preprocessor_class.new(context: context).execute
    end

    def execute_business_rules(pre_processed_data)
      execution_service_class.new(context: execution_context).execute(pre_processed_data)
    end

    def execution_context
      context.except(:entity).merge(rule_filter: rule_filter)
    end

    def rule_filter
      filter = {
        module_type: context[:module_type].to_sym,
        form_type: (context[:action] == :create) ? :new_form : :edit_form,
        user_type: context[:current_user].agent? ? :agent : :requester,
        rule_type: :both,
        workspace_id: context[:workspace_id]
      }
      if move_workspace_action?
        filter[:filter_by_move_form_action] = true
        filter[:workspace_id] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, context[:workspace_id].to_i]
      end
      filter
    end

    def move_workspace_action?
      ::Itil::ApiProblemConstants::MOVE_WS_ACTIONS.include?(context[:action])
    end

    def success_result
      response_builder_class.new(success: true, response: {}, errors: [], private_api: context[:private_api])
    end
  end
end
