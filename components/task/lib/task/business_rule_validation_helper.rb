# frozen_string_literal: true

module Task
  module BusinessRuleValidationHelper
    private

    def validate_business_rules(action, params_validation_result = nil)
      br_validator = build_br_validator(action)
      params_validator = params_validation_result.item

      execution_processor = ::ItilBusinessRuleCore::BusinessRuleExecutionProcessor.new(
        br_validator: br_validator,
        params_validator: params_validator,
        options: post_exec_options
      )
      validation_result = execution_processor.execute

      return params_validation_result unless br_error?(validation_result)
      return success_response if validation_result.success?

      failure_response(validation_result)
    end

    def build_br_validator(action)
      ::ItilBusinessRuleCore::Validator.new(
        context: build_context(action),
        preprocessor_class: ::Task::Services::BusinessRule::PreProcessor
      )
    end

    def build_context(action)
      {
        entity: @item,
        params: task_params,
        current_user: ::User.current,
        action: action,
        module_type: @task_parent_mod,
        private_api: options[:private_api?] || false,
        workspace_id: @item.workspace&.workspace_condition
      }
    end

    def success_response
      build_response(success: true, item: @item)
    end

    def post_exec_options
      {
        br_validation_excludes: options[:br_validation_excludes],
        exclude_unmandated_fields: true,
        br_field_mappings: {}
      }
    end

    def failure_response(br_result)
      formatted_errors = ::ItilBusinessRuleCore::ControllerUtil.populate_br_errors(
        br_result.errors, br_result.private_api
      )

      @item.errors.add(:business_rules, message: formatted_errors)

      response = build_response(success: false, item: @item)
      response.options[:business_rule_errors] = true
      response
    end

    def validate_business_rules?
      return false if @skip_validation
      return false unless business_rule_supported_module?

      business_rule_enabled?
    end

    def business_rule_supported_module?
      [::Itil::Change, ::Itil::Problem, ::Helpdesk::Ticket].any? { |klass| @parent_obj.is_a?(klass) }
    end

    def br_error?(validation_result)
      validation_result.is_a?(::ItilBusinessRuleCore::ValidationResult)
    end

    def business_rule_enabled?
      ::Account.current.itsm_task_business_rule?
    end
  end
end
