# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module ConfigImport
        class ConditionsResolver
          def initialize(context, value_resolver_cls: ::ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver)
            @context = context
            @value_resolver_cls = value_resolver_cls
          end

          def call(condition)
            resolve_custom_field_name(condition)
            resolve_custom_field_value(condition)
            condition
          end

          private

          attr_reader :context, :value_resolver_cls

          def resolve_custom_field_name(condition_data)
            field_type = condition_data[:evaluate_on].to_sym
            field = find_field_by_id(condition_data[:name], field_type) if context.transform_field_name?(condition_data[:name])
            condition_data[:name] = field.name if field && !field.nil?
            condition_data
          end

          def resolve_custom_field_value(condition)
            field_value = condition[:value]
            return condition if field_value.blank?

            field_name = (condition[:data_source] || condition[:name]).to_sym
            if condition[:placeholder]
              condition[:value] = resolve_placeholder_value(field_value)
            else
              condition[:value] = value_resolver.resolve_value(field_name, field_value, :condition, condition[:evaluate_on])
            end
            condition
          end

          def resolve_placeholder_value(field_value)
            type, f_api_name = field_value.split('.')
            field_name = fetch_field_name(f_api_name, type)
            "#{type}.#{field_name}"
          end

          def fetch_field_name(field_name, field_type = :ticket)
            field = find_field_by_id(field_name, field_type) if field_name.is_a?(Integer)
            field.nil? ? field_name : field.name
          end

          def find_field_by_id(field_id, field_type = :ticket)
            fields = context.fields_based_on_type(field_type)
            fields.detect { |field| field.id == field_id }
          end

          def value_resolver
            @_value_resolver ||= value_resolver_cls.new(context)
          end
        end
      end
    end
  end
end
