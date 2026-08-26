# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      class BusinessRuleExportBase
        include SandboxSdk::Util

        attr_accessor :business_rule, :result_hash, :options
        def initialize(business_rule:, result_hash:, options: {})
          @business_rule = business_rule
          @result_hash = result_hash
          @options = options
        end

        def transform
          ItilBusinessRule::Services::InstanceManagement::ConfigExport::RuleDataTransformer.new(self).call(result_hash)
        end

        # can be overridden
        def transform_field_name(field_name, _evaluate_on)
          field_name
        end

        # overridden
        def transform_status_value(field_value)
        end

        # overidden
        def fields_based_on_type(_type = nil)
        end

        # can be overidden
        def choice_column(_field, _type)
          :display_id
        end

        def add_sandbox_marker(model_obj, configuration_type, field: nil)
          return unless model_obj

          workspace_id = model_obj.respond_to?(:workspace_id) ? model_obj.workspace_id : business_rule.workspace_id
          entity_id = marker_entity_id(model_obj, field)
          marker_id = fetch_sandbox_marker(business_rule, model_obj.class.name, configuration_type, entity_id, :rule_data, workspace_id, :sandbox)

          if field
            choice_marker_obj = business_rule.sandbox_data[:api_markers].detect { |marker| marker_id.include?(marker[:marker_id]) }
            add_filter_conditions_to_marker(choice_marker_obj, field) if choice_marker_obj
          end

          marker_id
        end

        # Can be overridden to customize entity_id format for marker creation
        # For example, formserv choices may need appended format: "field_id$$choice_id"
        def marker_entity_id(model_obj, field)
          model_obj.id
        end

        # can be overriden
        def add_filter_conditions_to_marker(marker_obj, field)
        end
      end
    end
  end
end
