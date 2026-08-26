# frozen_string_literal: true

module ItilBusinessRuleCore
  module Concerns
    module BusinessRulesConcern
      extend ActiveSupport::Concern

      included do
        cattr_accessor :br_preprocessor_class
      end

      module ClassMethods
        def validate_business_rules(options = {})
          self.br_preprocessor_class = options.fetch(:preprocessor)

          before_opts = {}
          before_opts[:only] = options[:only] if options[:only]
          before_opts[:except] = options[:except] if options[:except]

          before_opts[:if] = options[:if] if options[:if]

          before_action :validate_br, **before_opts
        end
      end

      def validate_br
        processor = ::ItilBusinessRuleCore::BusinessRuleExecutionProcessor.new(
          br_validator: br_validator,
          params_validator: params_validator,
          options: post_exec_options
        )
        result = processor.execute
        process_validation_result(result)
      end

      private

      def br_validator
        @br_validator ||= validator_class.new(
          context: br_context,
          preprocessor_class: preprocessor_class
        )
      end

      def preprocessor_class
        self.class.br_preprocessor_class || raise("preprocessor_class not configured")
      end

      def br_context
        {
          entity: br_entity,
          params: br_params,
          current_user: current_user,
          workspace_id: br_workspace_id,
          action: action_name.to_sym,
          module_type: br_module_type,
          private_api: ember_source?,
          is_mobile: is_native_mobile?
        }
      end

      def validator_class
        ::ItilBusinessRuleCore::Validator
      end

      # params methods can be overriden in controller if needed
      def br_entity
        @item
      end

      def br_params
        params[cname].dup
      end

      def br_workspace_id
        br_entity.workspace.workspace_condition
      end

      def br_module_type
        cname.to_sym
      end

      def process_validation_result(validation_result)

        return render_params_validation_errors(validation_result) if !br_error?(validation_result)

        render_business_rule_errors(validation_result) unless validation_result.success?
      end

      def exclude_unmandated_fields?
        false
      end

      def post_exec_options
        {
          br_validation_excludes: params['br_validation_excludes'],
          exclude_unmandated_fields: exclude_unmandated_fields?,
          br_field_mappings: br_field_mappings
        }
      end

      # Override in controller if needed
      def br_field_mappings
        {}
      end

      # Override in controller to return the validator object (e.g., @itil_validation)
      def params_validator
        nil
      end

      def br_error?(result)
        result.is_a?(::ItilBusinessRuleCore::ValidationResult)
      end

      def render_params_validation_errors(validator)
        render_custom_errors(validator, true)
      end

      def render_business_rule_errors(validation_result)
        errors = validation_result.formatted_errors

        if ember_source?
          @response_data = errors
          render "/response", status: @response_data.delete(:status)
        else
          render_errors(errors[:errors])
        end
      end
    end
  end
end
