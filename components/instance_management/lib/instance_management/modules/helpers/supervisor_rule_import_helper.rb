# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Helpers
      module SupervisorRuleImportHelper
        include SupervisorRuleHelper
        extend ActiveSupport::Concern

        def resolve_rule_components(component_data, custom_nested_field, data_kind)
          component_data.each do |c_data|
            next if c_data[:based_on].present?
            entity_field = c_data[:field_type].present? || custom_nested_field || c_data[:nested_rules].present?
            resolve_nested_fields(c_data, data_kind, entity_field) if c_data[:nested_rules].present?
            method_name = "resolve_#{c_data[:name]}"
            send(method_name, c_data) if !entity_field && respond_to?(method_name)
            c_data[:value] = resolve_value(c_data[:value], c_data[:name].to_sym, entity_field) if c_data[:value].present?
            c_data[:name] = resolve_component_field_name(c_data[:name], c_data[:field_type], data_kind, entity_field)
          end
        end

        def resolve_nested_fields(c_data, data_kind, entity_field)
          c_data[:category_name] = resolve_component_field_name(c_data[:category_name], c_data[:field_type], data_kind, entity_field) if c_data[:category_name].present?
          resolve_rule_components(c_data[:nested_rules], c_data[:nested_rules].present?, data_kind)
        end

        def resolve_value(field_value, field_name, entity_field)
          if field_value.is_a?(Array)
            field_value.map! { |val| resolve_value_from_api_name(val, field_name, entity_field)&.to_s }
          elsif field_value.present?
            field_value = resolve_value_from_api_name(field_value, field_name, entity_field)&.to_s
          end
          field_value
        end

        def resolve_value_from_api_name(field_value, field_name, entity_field)
          case
          when field_name == :source
            resolve_source_value(field_value)
          when field_name == :status
            resolve_status_value(field_value)
          when field_name == :workspace_id
            Account.current.workspaces_from_cache.find_by(api_name: field_value)&.display_id || field_value
          when Va::Constants::WF_LOOKUP_CLASS_MAPPER.key?(field_name) && !entity_field
            resolve_lookup_value(field_name, field_value)
          when Va::Constants::WF_LOOKUP_CLASS_MAPPER.value?(field_name) && !entity_field
            lookup_value_by_class(field_name, field_value)
          when fields_list.any? { |field| field.api_name.eql?(field_name.to_s) } && entity_field
            resolve_field_value(field_value, field_name)
          else
            if workspace_config_migration?
              field = fields_list.detect { |field| field.name.eql?(field_name.to_s) }
              ticket_type_val = ticket_type_value(field, field_value)
              return ticket_type_val if ticket_type_val.present?
            end
            field_value
          end
        end

        def ticket_type_value(field, field_value)
          return if field.blank? || !field.respond_to?(:ticket_type_field?) || !field.ticket_type_field?

          resolve_ticket_type_val(field_value)
        end

        def resolve_field_value(field_value, field_name)
          field = fields_list.detect { |field| field.api_name.eql?(field_name.to_s) }
          ticket_type_val = ticket_type_value(field, field_value)
          return ticket_type_val if ticket_type_val.present?

          return field_value unless field && field.field_type.in?(CUSTOM_FIELD_FOR_COL_NAME)
          data_source = field_data_source(field)
          return resolve_value_from_api_name(field_value, data_source, false) if data_source.present?
          resoved_value = resolve(field_choice_module_type, field_value)
          (field.multi_select_field? && resoved_value.is_a?(Integer)) ? field.picklist_values.find(resoved_value)&.display_id : resoved_value
        end

        def resolve_ticket_type_val(field_value)
          return field_value unless workspace_config_migration?

          ticket_types = Workspace.current.ticket_types_from_cache.collect(&:value)
          field_value.in?(ticket_types) ? field_value : ticket_types.first
        end

        def resolve_component_field_name(field_name, field_type, data_kind, entity_field)
          return field_name if field_name.blank? || field_name == 'set_nested_fields' || !entity_field

          field_id = resolve(field_module_type, field_name)
          return field_name if field_id.blank?

          field = fields_list.detect { |field| field.id.eql?(field_id) }
          return field_name if field.blank?

          (!field_type.in?(CUSTOM_FIELD_FOR_COL_NAME) || ((field_type == 'custom_lookup') && (data_kind == :action))) ? field.name : field_column_name(field)
        end

        def resolve_source_value(field_value)
          Account.current.ticket_sources_from_cache.detect { |source| source.api_name.eql?(field_value.to_s) }&.choice_id || field_value
        end

        def resolve_status_value(field_value)
          Account.current.ticket_statuses.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
        end

        def resolve_hours_since_custom_status(condition)
          condition[:status_id] = resolve_status_value(condition[:status_id])
        end

        def resolve_lookup_value(field_name, field_value)
          class_name = Va::Constants::WF_LOOKUP_CLASS_MAPPER[field_name]
          lookup_value_by_class(class_name, field_value)
        end

        def lookup_value_by_class(class_name, field_value)
          model_class = ActiveRecord::Base.const_get(class_name.to_s)
          resolve(model_class.new.safe_send(:configuration_name), field_value)
        end

        def resolve_add_task(c_data)
          c_data[:assign_to] = resolve_value(c_data[:assign_to], :user_id, false) if !GROUP_DEFAULT_VALUE.include?(c_data[:assign_to])
          c_data[:workspace_id] = resolve_value(c_data[:workspace_id], :workspace_id, false) if c_data.key?(:workspace_id)
          c_data[:group_belongs] = resolve_value(c_data[:group_belongs], :group_id, false) if !GROUP_DEFAULT_VALUE.include?(c_data[:group_belongs])
          c_data[:custom_field] = resolve_task_custom_fields(c_data[:custom_field]) if c_data.key?(:custom_field) && !GROUP_DEFAULT_VALUE.include?(c_data[:custom_field])
        end

        def resolve_task_custom_fields(comp_hash = {})
          task_form_mod = module_name.to_s.include?('task') ? parent_entity : module_name
          task_custom_fields_hash = Task::TaskFormHelper.task_form_fields(Account.current, task_form_mod).each_with_object({}) { |field, hash| hash[field.api_name] = field if field.custom }.with_indifferent_access
          comp_hash.each_with_object({}) do |(field_api_name, field_value), hash|
            field = task_custom_fields_hash[field_api_name]
            next if field.blank?
            hash[field.name] = field.field_type.eql?(:custom_dropdown) ? (field.choices.find { |choice| choice.api_name.eql?(field_value) }&.id || field_value) : field_value
          end.deep_symbolize_keys!
        end

        def resolve_send_email_to_requester(c_data)
          return if c_data[:email_from].blank?

          c_data[:email_from] = resolve_value(c_data[:email_from], :user_id, false)
        end

        def resolve_send_email_to_agent(c_data)
          c_data[:email_from] = resolve_value(c_data[:email_from], :user_id, false) if c_data.key?(:email_from) && !GROUP_DEFAULT_VALUE.include?(c_data[:email_from])
          c_data[:email_to] = resolve_value(c_data[:email_to], :user_id, false) if c_data[:email_to].present? && !GROUP_DEFAULT_VALUE.include?(c_data[:email_to])
          c_data[:email_body] = update_inline_image_references(c_data.delete(:inline_images), c_data[:email_body].to_s)
        end
        alias :resolve_send_email_to_requester :resolve_send_email_to_agent

        def resolve_send_email_to_group(c_data)
          c_data[:email_from] = resolve_value(c_data[:email_from], :user_id, false) if c_data.key?(:email_from) && !GROUP_DEFAULT_VALUE.include?(c_data[:email_from])
          c_data[:email_to] = resolve_value(c_data[:email_to], :group_id, false) if c_data[:email_to].present? && !GROUP_DEFAULT_VALUE.include?(c_data[:email_to])
          c_data[:email_body] = update_inline_image_references(c_data.delete(:inline_images), c_data[:email_body].to_s)
        end

        def resolve_add_comment(action)
          action[:comment] = update_inline_image_references(action.delete(:inline_images), action[:comment].to_s)
        end

        def update_inline_image_references(inline_images, content)
          inline_images.blank? && (return content)

          helper = Object.new.extend(InstanceManagement::Modules::Concerns::EmailNotificationConcern)
          inline_images.each do |src_url, att_attrs|
            attachment_id = att_attrs.delete(:id)
            target_url = helper.safe_send(:fetch_attachment, attachment_id, att_attrs)
            target_url.present? && content.gsub!(src_url.to_s, target_url)
          end
          content
        end
      end
    end
  end
end
