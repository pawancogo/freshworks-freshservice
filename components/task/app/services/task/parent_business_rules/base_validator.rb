# frozen_string_literal: true

module Task
  module ParentBusinessRules
    class BaseValidator
      attr_reader :parent, :action_name, :params, :controller

      def initialize(parent:, action_name:, params:, controller:)
        @parent = parent
        @action_name = action_name
        @params = params
        @controller = controller
      end

      def validate
        raise NotImplementedError, "#{self.class} must implement #validate"
      end

      def validate_and_collect_errors
        raise NotImplementedError, "#{self.class} must implement #validate_and_collect_errors"
      end

      protected

      def success_result
        { valid: true, errors: nil }
      end

      def failure_result(message, additional_data = {})
        {
          valid: false,
          errors: {
            error_type: 'parent_business_rules',
            action: task_action_constant,
            message: message
          }.merge(additional_data)
        }
      end

      def resolved_action_name
        case action_name.to_sym
        when :update_tasks
          task_action = controller.instance_variable_get(:@task_action) || params[controller.cname]&.dig('action')
          (task_action && task_action.to_sym) || :update
        when :update_dependency, :quick_action
          :update
        else
          action_name.to_sym
        end
      end

      def task_action_constant
        Constants::ACTION_TO_TASK_ACTION_NAME[resolved_action_name]
      end

      def parent_module_type
        parent.class.name.demodulize.downcase.to_sym
      end

      def parent_workspace_id
        parent.workspace_id
      end

      def private_api?
        controller.try(:ember_source?) || false
      end

      def mobile?
        controller.try(:is_native_mobile?) || false
      end
    end
  end
end
