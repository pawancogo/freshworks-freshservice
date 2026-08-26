# frozen_string_literal: true

module Task
  module ParentBusinessRules
    class ItilBusinessRulesV2Validator < BaseValidator
      def validate
        execute_validation
      end

      # For bulk operations: validates without rendering, returns error info
      def validate_and_collect_errors
        pre_processor_result = run_preprocessor
        return success_result if pre_processor_result.response.blank?

        execution_result = run_executor(pre_processor_result)

        if execution_result.present? && !execution_result.success?
          failure_result_with_br_errors(execution_result.errors)
        else
          success_result
        end
      end

      private

      def execute_validation
        validation_result = br_validator.validate

        if validation_result.present? && !validation_result.success?
          error_handler.handle_itil_business_rules_errors(validation_result)
          return false
        end

        true
      end

      def failure_result_with_br_errors(br_errors)
        failure_result(
          format_br_message(br_errors),
          { br_errors: br_errors }
        )
      end

      def format_br_message(br_errors)
        return default_br_message if br_errors.blank?

        first_error = br_errors.first
        field_label = first_error[:field_label] || first_error[:field_display_name]
        "Business Rules Violated - #{field_label} #{first_error[:error_type]}"
      end

      def default_br_message
        I18n.t("js_translations.business_rules.error_messages.#{task_action_name}_disabled")
      end

      def run_preprocessor
        preprocessor_class.new(context: preprocessor_context).execute
      end

      def preprocessor_context
        {
          entity: parent,
          params: {},
          current_user: ::User.current,
          action: :update,
          is_mobile: mobile?,
          module_type: parent_module_type,
          private_api: private_api?,
          param_type: :problem_details
        }
      end

      def run_executor(pre_processor_result)
        ItilBusinessRule::ExecutionService.new(context: executor_context).execute(pre_processor_result)
      end

      def executor_context
        {
          entity: parent,
          action: :update,
          is_mobile: mobile?,
          private_api: private_api?,
          rule_filter: rule_filter,
          br_action_explicit_verify: task_action_name,
          explicit_br_actions: ::BusinessRules::Constants::TASK_BR_ACTIONS
        }
      end

      def rule_filter
        {
          module_type: parent_module_type,
          form_type: nil,
          user_type: :agent
        }
      end

      def br_validator
        ::ItilBusinessRuleCore::Validator.new(
          context: validator_context,
          preprocessor_class: preprocessor_class
        )
      end

      def preprocessor_class
        "#{parent.class.name.demodulize}::Services::BusinessRule::PreProcessor".constantize
      end

      def validator_context
        {
          entity: parent,
          params: {},
          current_user: ::User.current,
          action: preprocessor_action,
          is_mobile: mobile?,
          module_type: parent_module_type,
          private_api: private_api?,
          workspace_id: parent.workspace&.workspace_condition,
          br_action_explicit_verify: task_action_name,
          explicit_br_actions: ::BusinessRules::Constants::TASK_BR_ACTIONS
        }
      end

      # Always use :update for preprocessing - BR field states are defined for edit form
      # Task action validation (add_task, edit_task, delete_task) checks field states
      # which are only populated for :update action
      def preprocessor_action
        :update
      end

      def task_action_name
        Constants::ACTION_TO_TASK_ACTION_NAME[resolved_action_name]
      end

      def error_handler
        @error_handler ||= ::Task::ParentBusinessRules::ErrorHandler.new(controller: controller, parent: parent)
      end
    end
  end
end
