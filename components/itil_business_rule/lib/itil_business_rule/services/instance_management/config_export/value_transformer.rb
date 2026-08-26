# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module ConfigExport
        class ValueTransformer
          def initialize(context)
            @context = context
          end

          def transform_value(field_name, field_value, type = :action, evaluate_on = nil)
            if field_value.is_a?(Array)
              field_value.map! { |val| transform_value_to_api_name(field_name, val, type, evaluate_on) }
            elsif field_value.present?
              field_value = transform_value_to_api_name(field_name, field_value, type, evaluate_on)
            end
            field_value
          end

          private

          attr_reader :context

          def transform_value_to_api_name(field_name, field_value, type, evaluate_on)
            case field_name
            when :status
              context.transform_status_value(field_value)
            when :workspace_id, :workspace_ids
              transform_workspace(field_value)
            when *ItilBusinessRule::InstanceManagement::Constants::LOOKUP_CLASS_MAPPER.keys
              field_name = context.transform_field_name(field_name, evaluate_on)
              transform_lookup_value(field_name, field_value)
            when ->(name) { field_exists?(name) }
              transform_custom_field_value(field_name, field_value, type, evaluate_on)
            else
              field_value
            end
          end

          def transform_workspace(field_value)
            workspace = Account.current.workspaces_from_cache_by_display_ids[field_value.to_i]
            context.add_sandbox_marker(workspace, :WorkspaceConfiguration)
          end

          def transform_lookup_value(field_name, field_value)
            class_name = ItilBusinessRule::InstanceManagement::Constants::LOOKUP_CLASS_MAPPER[field_name].to_s
            class_obj = ActiveRecord::Base.const_get(class_name)
            lookup_object = class_obj.find_by(id: field_value)
            context.add_sandbox_marker(lookup_object, class_obj.new.safe_send(:configuration_name))
          end

          def transform_custom_field_value(field_name, field_value, type, evaluate_on)
            field = find_field_by_name(field_name)
            return field_value unless field
            return field_value unless context.should_transform_field?(field)

            matched_choice = find_matching_choice(field, field_value, type)
            return field_value if matched_choice.blank?

            context.add_sandbox_marker(matched_choice, context.picklists_configuration_type(:custom_field), field: field)
          end

          def find_matching_choice(field, field_value, type)
            column = context.choice_column(field, type)
            choices = context.field_picklists(field)
            choices.detect { |choice| choice.safe_send(column).to_s == field_value.to_s }
          end

          def field_exists?(field_name)
            context.fields_based_on_type.any? { |field| field.name.to_s == field_name.to_s }
          end

          def find_field_by_name(field_name)
            context.fields_based_on_type.detect { |field| field.name.to_s == field_name.to_s }
          end
        end
      end
    end
  end
end
