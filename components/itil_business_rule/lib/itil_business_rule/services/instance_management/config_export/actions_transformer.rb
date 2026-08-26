# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module ConfigExport
        class ActionsTransformer
          def initialize(context, value_transformer_cls: ::ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer)
            @context = context
            @value_transformer_cls = value_transformer_cls
            @module_key = rule_module_type
          end

          def call(action_data)
            transform_action_values(action_data)
            transform_nested_field_name(action_data)
            transform_action_names(action_data)
            action_data
          end

          private

          attr_reader :context, :module_key, :value_transformer_cls

          def transform_action_names(action_data)
            values = action_data[:name]
            values = values.map { |val| field_api_name(val, module_key) }
            action_data[:name] = values
            action_data
          end

          def transform_nested_field_name(action_data)
            return action_data if action_data[:nested_levels].blank?

            nested_fields = context.fields_based_on_type.select { |field| action_data[:nested_levels].include?(field.name) }
            return action_data if nested_fields.empty?

            action_data[:nested_levels] = nested_fields.map { |field| context.add_sandbox_marker(field, context.field_configuration_type) }
            action_data
          end

          def transform_action_values(action_data)
            return action_data if action_data[:values].blank?
            field_values = action_data[:values]
            if field_values[0].is_a?(Hash)
              transform_nested_action_values(action_data)
            else
              field_name = action_data[:data_source] || action_data[:name][0]
              action_data[:values] = value_transformer.transform_value(field_name.to_sym, field_values)
            end
            action_data
          end

          def transform_nested_action_values(action_data)
            field_name = action_data[:name][0]
            field = context.fields_based_on_type.detect { |field| field.name.eql?(field_name) }
            return action_data if field.blank?

            context.add_sandbox_marker(field, context.field_configuration_type)
            picklists = field.category_field? ? Account.current.category_picklist_values : context.field_picklists(field)
            action_data[:values] = transform_nested_options(action_data[:values], picklists)
            action_data
          end

          def transform_nested_options(nested_choices, picklists, level = 1)
            return nested_choices if level > 3
            nested_choices.each do |nested_choice|
              picklist = picklists.detect { |choice| choice.display_id.eql?(nested_choice[:display_id]) }
              next if picklist.blank?

              nested_choice[:display_id] = context.add_sandbox_marker(picklist, context.picklists_configuration_type(:custom_nested_field))
              nested_choice[:nested_options] = transform_nested_options(nested_choice[:nested_options], picklist.sub_picklist_values, level + 1) if nested_choice[:nested_options].present?
            end
            nested_choices
          end

          def field_api_name(field_name, field_type = :ticket)
            context.field_api_name(field_name, field_type)
          end

          def rule_module_type
            ::ItilBusinessRule::Constants::MODULE_TYPE_BY_KEY[context.business_rule.module_type]
          end

          def value_transformer
            @_value_transformer ||= value_transformer_cls.new(context)
          end
        end
      end
    end
  end
end
