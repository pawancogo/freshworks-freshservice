# frozen_string_literal: true

module Task
  module ParentBusinessRules
    class ErrorHandler
      attr_reader :controller, :parent

      def initialize(controller:, parent:)
        @controller = controller
        @parent = parent
      end

      # V1 Business Rules (Ticket/Change) - errors are string messages
      def handle_exec_business_rules_errors
        return unless parent.errors[:business_rules].any?

        if ember_source?
          br_errors = parent.errors[:business_rules].map { |msg| { error_type: :validation, field_display_name: msg } }
          formatted_errors = formatted_br_errors(br_errors)
          handle_br_errors(formatted_errors)
        else
          handle_br_errors(parent.errors)
        end
      end

      # V2 Business Rules (Problem) - errors are already in correct format
      def handle_itil_business_rules_errors(execution_result)
        return if execution_result.blank?

        formatted_errors = formatted_br_errors(execution_result.errors)
        if ember_source?
          handle_br_errors(formatted_errors)
        else
          handle_br_errors(formatted_errors[:errors])
        end
      end

      private

      def ember_source?
        controller.send(:ember_source?)
      end

      def formatted_br_errors(br_errors)
        ItilBusinessRuleCore::ControllerUtil.populate_br_errors(br_errors, ember_source?)
      end

      def handle_br_errors(errors)
        if ember_source?
          controller.instance_variable_set(:@response_data, errors)
          controller.send(:render, '/response', status: errors.delete(:status))
        else
          controller.send(:render_errors, errors)
        end
      end
    end
  end
end
