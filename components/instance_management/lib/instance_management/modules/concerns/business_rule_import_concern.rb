# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Concerns
      module BusinessRuleImportConcern
        extend ActiveSupport::Concern

        attr_accessor :nested_choice_type

        def scoper
          Workspace.current.ws_business_rules.by_module(module_name).order(position: :asc)
        end

        def export(model)
          BusinessRuleBlueprint.render_as_hash(model, view: :config_export)
        end

        def import(business_rule, api_name, model_hash, import_options = {})
          business_rule ||= scoper.new({api_name: api_name})
          resolve_rule_data(model_hash)
          model_hash.delete(:position) if selective_sync?
          business_rule.assign_attributes(model_hash)
          business_rule.save!
          import_result(:completed, business_rule)
        end

        def find_model_instance(model_class, config, workspace_id)
          Account.current.business_rules.find_by(workspace_id: workspace_id, api_name: config.entity_api_name, module_type: BusinessRules::Constants::MODULE_TYPE[module_name.to_sym])
        end

        def resolve_rule_data(result_hash)
          resolve_actions(result_hash)
          resolve_conditions(result_hash)
          result_hash
        end

        def resolve_actions(result_hash)
          actions = result_hash.dig(:rule_data, :action_data, :action)
          return result_hash if actions.blank?
          actions.each do |action|
            resolve_action_names(action)
            resolve_nested_field_name(action)
            resolve_action_values(action)
            resolve_custom_object_data_source_in_action(action)
          end
          result_hash[:rule_data][:action_data][:action] = actions
        end

        def resolve_conditions(result_hash)
          condition_data = result_hash.dig(:rule_data, :condition_data, :all) || result_hash.dig(:rule_data, :condition_data, :any)
          return result_hash if condition_data.blank?
          condition_data.each do |condition|
            resolve_custom_field_name(condition)
            resolve_custom_field_value(condition)
            resolve_custom_object_data_source_in_condition(condition)
          end
          result_hash
        end

        def resolve_custom_object_data_source_in_action(action)
          bo_api_name = action.delete(:bo_api_name)
          return if bo_api_name.blank?
          bo_id = resolve_custom_object_data_source(bo_api_name, action)
          action[:data_source] = "bo_#{bo_id}" if bo_id.present?
        end

        def resolve_custom_object_data_source_in_condition(condition)
          bo_api_name = condition.delete(:bo_api_name)
          is_lookup = %w(custom_lookup custom_lookup_bigint custom_multi_lookup).include?(condition[:field_type]) && %w[ticket change service_request current_entity].include?(condition[:evaluate_on])

          return unless is_lookup && bo_api_name.present?

          bo_id = resolve_custom_object_data_source(bo_api_name, condition)
          condition[:data_source] = "bo_#{bo_id}" if bo_id.present?
        end

        def resolve_custom_object_data_source(bo_api_name, context)
          bo_id = resolve(:BusinessObjectConfiguration, bo_api_name)
          if bo_id.present?
            bo_id
          else
            Rails.logger.info('message = Custom Object data source api_name in Business Rule condition resolved to blank ID '\
              "| api_name = #{bo_api_name.inspect} | ID = #{bo_id.inspect} | context = #{context.inspect}")
            nil
          end
        end

        def resolve_action_names(action_data)
          values = action_data[:name]
          values.map! do |val|
            if val.is_a?Hash
              f_type = val[:type] || field_type
              val = val[:name]
            else
              f_type = field_type
            end
            fetch_field_name(val, f_type)
          end
          action_data[:name] = values
          action_data
        end

        def resolve_nested_field_name(action_data)
          return action_data if action_data[:nested_levels].blank?
          nested_fields_name = fields_list.select { |field| field.safe_send(:entity_api_name).in?(action_data[:nested_levels]) }.collect(&:name)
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
            action_data[:values] = resolve_value(field_name.to_sym, field_values)
          end
          action_data
        end

        def resolve_nested_action_values(action_data)
          field_name = action_data[:name][0]
          field = fields_list.detect { |field| field.name.eql?(field_name) }
          return action_data if field.blank?
          if field.category_field?
            self.nested_choice_type = 'category'
            action_data[:values] = resolve_category_options(action_data[:values], Account.current.category_picklist_values)
          else
            self.nested_choice_type = 'custom_nested_field'
            action_data[:values] = resolve_nested_options(action_data[:values], field.picklist_values)
          end
          action_data
        end

        def resolve_nested_options(nested_choices, picklists, level = 1)
          return nested_choices if level > 3
          nested_choices.each do |nested_choice|
            resolved_value = resolve(nested_choice_module_type, nested_choice[:display_id])
            picklist = picklists.find_by(id: resolved_value)
            next if picklist.blank?
            nested_choice[:display_id] = picklist.display_id
            nested_choice[:nested_options] = resolve_nested_options(nested_choice[:nested_options], picklist.picklist_values, level + 1) if nested_choice[:nested_options].present?
          end
          nested_choices
        end

        def resolve_category_options(nested_choices, picklists, level = 1)
          return nested_choices if level > 3
          nested_choices.each do |nested_choice|
            resolved_value = resolve(nested_choice_module_type, nested_choice[:display_id])
            picklist = picklists.find_by(id: resolved_value)
            next if picklist.blank?
            nested_choice[:display_id] = picklist.display_id
            nested_choice[:nested_options] = resolve_category_options(nested_choice[:nested_options], picklist.sub_picklist_values, level + 1) if nested_choice[:nested_options].present?
          end
          nested_choices
        end

        def resolve_custom_field_name(condition_data)
          field_type = condition_data[:evaluate_on].to_sym
          field, field_id = field_by_api_name(condition_data[:name], field_type)
          return condition_data if field.blank? && field_id.blank?
          if field.blank?
            condition_data[:name] = field_id
          else
            condition_data[:name] = field.name
            condition_data[:column_name] = field_column_name(field) if condition_data[:column_name].present?
          end
          condition_data
        end

        def field_by_api_name(field_name, field_type = :ticket)
          fields = fields_based_on_type(field_type)
          field_id = resolve(field_module_type(field_type), field_name)
          return fields.detect { |field| field.id.eql?(field_id) }, field_id
        end

        def fetch_field_name(field_name, field_type = :ticket)
          field, field_id = field_by_api_name(field_name, field_type)
          if field.blank?
            field_id || field_name
          else
            field.name
          end
        end

        def resolve_custom_field_value(condition)
          field_value = condition[:value]
          return condition if field_value.blank?
          field_name = (condition[:data_source] || condition[:name]).to_sym
          if condition[:placeholder]
            condition[:value] = resolve_placeholder_value(field_value)
          else
            condition[:value] = resolve_value(field_name, field_value, :condition, condition[:evaluate_on])
          end
          condition
        end

        def resolve_placeholder_value(field_value)
          type, f_api_name = field_value.split('.')
          field_name = fetch_field_name(f_api_name, type)
          "#{type}.#{field_name}"
        end

        def resolve_value(field_name, field_value, type = :action, evaluate_on = nil)
          if field_value.is_a?(Array)
            field_value.map! { |val| resolve_api_name_to_value(field_name, val, type, evaluate_on) }
          elsif field_value.present?
            field_value = resolve_api_name_to_value(field_name, field_value, type, evaluate_on)
          end
          type.eql?(:action) ? field_value : resolve_data_type(field_value)
        end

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
          when :source
            resolve_source_value(field_value)
          when :status
            resolve_status_value(field_value)
          when :workspace_id, :workspace_ids
            resolved_value = with_error_handling(:workspace_not_present) { resolve(:WorkspaceConfiguration, field_value) }
            Account.current.workspaces_from_cache.detect { |ws| ws.id == resolved_value }&.display_id || resolved_value
          when *BusinessRules::Constants::LOOKUP_CLASS_MAPPER.keys
            field_name = resolve_field_name(field_name, evaluate_on)
            resolve_lookup_value(field_name, field_value)
          when ->(name) { fields_list.any? { |field| field.name.eql?(name.to_s) } }
            resolve_field_value(field_name, field_value, type)
          when *BusinessRules::Constants::ITAM_LOOKUP_CLASS_MAPPER.keys
            field_name = resolve_field_name(field_name, evaluate_on)
            resolve_remote_config(field_name, field_value)
          else
            field_value
          end
        end

        # overridden
        def resolve_field_name(field_name, _evaluate_on)
          field_name
        end

        # overridden
        def resolve_source_value(field_value)
        end

        # overridden
        def resolve_status_value(field_value)
        end

        def resolve_lookup_value(field_name, field_value)
          class_name = BusinessRules::Constants::LOOKUP_CLASS_MAPPER[field_name].to_s
          model_class = ActiveRecord::Base.const_get(class_name)
          resolve(model_class.new.safe_send(:configuration_name), field_value)
        end

        def resolve_field_value(field_name, field_value, type)
          field = fields_list.detect { |field| field.name.eql?(field_name.to_s) }
          return field_value unless field && (field.field_type.eql?('custom_multi_select_dropdown') || field.field_type.eql?('custom_dropdown'))
          unless field_type.eql?(:service_request)
            resolved_value = resolve(field_choice_module_type, field_value)
            if resolved_value.is_a?(Integer)
              field.picklist_values.find_by(id: resolved_value)&.display_id || resolved_value
            else
              resolved_value
            end
          else
            picklists = field.picklist_values
            matched_picklist = picklists.detect { |choice| choice.safe_send(:entity_api_name).to_s.eql?(field_value) }
            col = choice_column(field, type)
            matched_picklist&.safe_send(col) || field_value
          end
        end

        # overridden
        def module_type
        end

        # overridden
        def fields_list
        end

        # overidden
        def fields_based_on_type(field_type)
        end

        # overridden
        def field_module_type(field_type)
        end

        # overidden
        def field_column_name(field)
        end

        # overidden
        def choice_column(_field, _type)
          :display_id
        end
      end
    end
  end
end
