# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Helpers
      module SupervisorRuleExportHelper
        include InstanceManagement::Modules::Helpers::SupervisorRuleHelper

        def transform_field_to_api_name(field_name, field_type, data_kind)
          fetch_by = fetch_by_attribute(field_type, data_kind)
          field = fields_list.detect { |field| field.safe_send(fetch_by).eql?(field_name) }

          construct_dependency(field, field_name, field_module_type)
        end

        # Transformation of custom field attributes belongs to add task action
        def transform_task_custom_fields(task_data = {})
          task_custom_fields_hash = fetch_task_custom_fields
          task_data.each_with_object({}) do |(field_name, field_value), hash|
            field = task_custom_fields_hash[field_name]
            raise("Dependency task field not found: #{field_name}") if field.blank?
            hash[field.api_name] = field.field_type.eql?(:custom_dropdown) ? (field.choices.find { |choice| choice.id.eql?(field_value) }&.api_name || field_value) : field_value
            construct_dependency(field)
          end.deep_symbolize_keys!
        end

        def fetch_task_custom_fields
          Task::TaskFormHelper.task_form_fields(Account.current, field_kind).each_with_object({}) { |field, hash| hash[field.name] = field if field.custom }.with_indifferent_access
        end

        # Transformation of attributes belongs to
        def transform_workspace_value(field_value)
          workspace = Account.current.workspaces_from_cache_by_display_ids[field_value.to_i]
          raise('Dependency not found: Workspace') if workspace.blank?

          workspace.api_name
        end

        def transform_value(field_name, field_value, fetch_attr = :name)
          return field_value if field_value.blank?

          Rails.logger.info "debug:: #{field_value.inspect}, field_name:: #{field_name}"
          if field_value.is_a?(Array)
            field_value.map! { |val| transform_value_to_api_name(val, field_name, fetch_attr) }
          else
            field_value = transform_value_to_api_name(field_value, field_name, fetch_attr)
          end
          field_value
        end

        def transform_value_to_api_name(field_value, field_name, fetch_attr)
          return field_value if field_value.in?(DEFAULT_VALUE) || field_name.blank?

          case field_name.to_sym
          when :source
            transform_source_value(field_value)
          when :status
            transform_status_value(field_value)
          else
            if Va::Constants::WF_LOOKUP_CLASS_MAPPER[field_name.to_sym].present?
              transform_default_lookup_value(field_name, field_value)
            elsif Va::Constants::WF_LOOKUP_CLASS_MAPPER.value?(field_name.to_sym)
              lookup_value_by_class(field_name, field_value)
            elsif fields_list.any? { |field| field.safe_send(fetch_attr) == field_name }
              transform_field_value(field_value, field_name, fetch_attr)
            else
              field_value
            end
          end
        end

        def transform_field_value(field_value, field_name, fetch_attr)
          field = fields_list.find { |field| field.safe_send(fetch_attr) == field_name }
          # custom_multi_select_dropdown custom_lookup custom_multi_lookup
          return field_value unless field&.field_type.in?(CUSTOM_FIELD_FOR_COL_NAME)

          data_source = field_data_source(field)
          return transform_value_to_api_name(field_value, data_source, fetch_attr) if data_source.present?

          matched_picklist = fetch_picklist(field, field_value, :display_id)
          construct_dependency(matched_picklist, field_value, field_choice_module_type)
        end

        def fetch_picklist(field, field_value, fetch_type)
          field.picklist_values.detect { |choice| choice[fetch_type].to_s.eql?(field_value.to_s) }
        end

        def transform_default_lookup_value(field_name, field_value)
          class_name = Va::Constants::WF_LOOKUP_CLASS_MAPPER[field_name.to_sym].to_s
          lookup_value_by_class(class_name, field_value)
        end

        def lookup_value_by_class(class_name, field_value)
          return field_value if field_value.blank? || field_value.in?(GROUP_DEFAULT_VALUE) || class_name.blank?

          model_class = ActiveRecord::Base.const_get(class_name.to_s)
          assoc_name = KLASS_TO_ASSOCIATION[class_name]
          if assoc_name.present?
            model = Account.current.safe_send(assoc_name).find_by(id: field_value)
          else
            model = model_class.find_by(id: field_value)
          end
          construct_dependency(model, field_value, model_class.new.safe_send(:configuration_name))
        end
      end
    end
  end
end
