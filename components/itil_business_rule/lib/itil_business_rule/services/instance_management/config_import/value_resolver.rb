# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module ConfigImport
        class ValueResolver
          def initialize(context)
            @context = context
          end

          def resolve_value(field_name, field_value, type = :action, evaluate_on = nil)
            if field_value.is_a?(Array)
              field_value.map! { |val| resolve_api_name_to_value(field_name, val, type, evaluate_on) }
            elsif field_value.present?
              field_value = resolve_api_name_to_value(field_name, field_value, type, evaluate_on)
            end
            (type == :action) ? field_value : resolve_data_type(field_value)
          end

          private

          attr_reader :context

          def resolve_data_type(field_value)
            if field_value.is_a?(Array)
              field_value.map! { |val| val.is_a?(Integer) ? val.to_s : val }
            else
              field_value = field_value.is_a?(Integer) ? field_value.to_s : field_value
            end
            field_value
          end

          def resolve_api_name_to_value(field_name, field_value, type, evaluate_on)
            case field_name
            when :status
              context.resolve_status_value(field_value)
            when :workspace_id, :workspace_ids
              Account.current.workspaces_from_cache.detect { |ws| ws.id == field_value }.try(:display_id) || field_value
            when ->(name) { context.fields_based_on_type.any? { |field| field.name == name.to_s } }
              resolve_field_value(field_name, field_value, type)
            else
              field_value
            end
          end

          def resolve_field_value(field_name, field_value, _type)
            field = context.fields_based_on_type.detect { |field| field.name == field_name.to_s }
            return field_value unless field
            return field_value unless context.should_transform_field?(field)

            picklists = context.field_picklists(field)
            if field_value.is_a?(Integer) || (field_value.is_a?(String) && field_value.to_s.include?('$$'))
              context.resolve_picklist_value_by_id(picklists, field_value)
            else
              field_value
            end
          end
        end
      end
    end
  end
end
