# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module ConfigExport
        class ConditionsTransformer
          def initialize(context, value_transformer_cls: ::ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer)
            @context = context
            @value_transformer_cls = value_transformer_cls
          end

          def call(condition)
            transform_custom_field_value(condition)
            transform_custom_field_name(condition)
            condition
          end

          private

          attr_reader :context, :value_transformer_cls

          def transform_custom_field_name(condition_data)
            field_type = condition_data[:evaluate_on].to_sym
            condition_data[:name] = field_api_name(condition_data[:name], field_type)
            condition_data
          end

          def transform_custom_field_value(condition)
            field_value = condition[:value]
            return condition if field_value.blank?

            field_name = (condition[:data_source] || condition[:name]).to_sym
            # revisit - check where placeholder is used
            if condition[:placeholder]
              condition[:value] = transform_placeholder_value(field_value)
            else
              condition[:value] = value_transformer.transform_value(field_name, field_value, :condition, condition[:evaluate_on])
            end
            condition
          end

          def transform_placeholder_value(field_value)
            type, f_name = field_value.split('.')
            value = field_api_name(f_name, type)
            return field_value if value.blank?

            "#{type}.#{value}"
          end

          def field_api_name(field_name, field_type = :ticket)
            context.field_api_name(field_name, field_type)
          end

          def value_transformer
            @_value_transformer ||= value_transformer_cls.new(context)
          end
        end
      end
    end
  end
end
