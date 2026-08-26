# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module ConfigImport
        class ActionsResolver
          def initialize(context, value_resolver_cls: ::ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver)
            @context = context
            @value_resolver_cls = value_resolver_cls
          end

          def call(action_data)
            resolve_action_names(action_data)
            resolve_nested_field_name(action_data)
            resolve_action_values(action_data)
            action_data
          end

          private

          attr_reader :context, :value_resolver_cls

          def resolve_action_names(action_data)
            values = action_data[:name]
            values.map! do |val|
              if val.is_a? Hash
                f_type = val[:type] || context.module_name
                val = val[:name]
              else
                f_type = context.module_name
              end
              fetch_field_name(val, f_type)
            end
            action_data[:name] = values
            action_data
          end

          def resolve_nested_field_name(action_data)
            return action_data if action_data[:nested_levels].blank?

            nested_fields_name = context.fields_based_on_type.select { |field| action_data[:nested_levels].include?(field.safe_send(:entity_api_name)) }.collect(&:name)
            return action_data if nested_fields_name.blank?

            action_data[:nested_levels] = nested_fields_name
            action_data
          end

          def resolve_action_values(action_data)
            return action_data if action_data[:values].blank?
            field_values = action_data[:values]

            if field_values[0].is_a?(Hash)
              resolve_nested_action_values(action_data)
            else
              field_name = action_data[:data_source] || action_data[:name][0]
              action_data[:values] = value_resolver.resolve_value(field_name.to_sym, field_values)
            end
            action_data
          end

          def resolve_nested_action_values(action_data)
            field_name = action_data[:name][0]
            field = context.fields_based_on_type.detect { |field| field.name == field_name }
            return action_data if field.blank?

            picklists = field.category_field? ? Account.current.category_picklist_values : context.field_picklists(field)
            action_data[:values] = resolve_nested_options(action_data[:values], picklists)
            action_data
          end

          def resolve_nested_options(nested_choices, picklists, level = 1)
            return nested_choices if level > 3
            nested_choices.each do |nested_choice|
              # api_name to id transformation is done before import as part of marker processor
              picklist = picklists.find_by(id: nested_choice[:display_id])
              next if picklist.blank?

              nested_choice[:display_id] = picklist.display_id
              nested_choice[:nested_options] = resolve_nested_options(nested_choice[:nested_options], picklist.sub_picklist_values, level + 1) if nested_choice[:nested_options].present?
            end
            nested_choices
          end

          def fetch_field_name(field_name, field_type = :ticket)
            field = find_field_by_id(field_name, field_type) if context.transform_field_name?(field_name)
            field.blank? ? field_name : field.name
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
