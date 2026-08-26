# frozen_string_literal: true

module Task
  module ParentBusinessRules
    class ItilBusinessRulesV1Validator < BaseValidator
      def validate
        return true unless action_configured?

        if action_restricted?
          error_handler.handle_exec_business_rules_errors
          return false
        end

        true
      end

      # For bulk operations: validates without rendering, returns error info
      def validate_and_collect_errors
        return success_result unless action_configured?

        if action_restricted?
          failure_result(format_exec_br_message)
        else
          success_result
        end
      end

      def format_exec_br_message
        I18n.t("js_translations.business_rules.error_messages.#{task_action_name}_disabled")
      end

      def task_action_name
        Constants::ACTION_TO_TASK_ACTION_NAME[resolved_action_name]
      end

      private

      def action_configured?
        controller.send(:br_action_configured?,
          parent_module_type,
          task_action_constant,
          parent_workspace_id
        )
      end

      def action_restricted?
        controller.send(:br_action_resticted?, parent, task_action_constant)
      end

      def error_handler
        @error_handler ||= ::Task::ParentBusinessRules::ErrorHandler.new(controller: controller, parent: parent)
      end
    end
  end
end
