# frozen_string_literal: true
module InstanceManagement
  module BusinessRuleExportConcern
    extend ActiveSupport::Concern

    attr_accessor :nested_choice_type

    def transform(result_hash, object, options = {})
      result_hash[:rule_data] = object.rule_data.deep_symbolize_keys!
      transform_actions(result_hash)
      transform_conditions(result_hash)
      return result_hash, dependency_hash
    end

    def transform_actions(result_hash)
      actions = result_hash.dig(:rule_data, :action_data, :action)
      return result_hash if actions.blank?
      actions.each do |action|
        transform_action_values(action)
        transform_nested_field_name(action)
        transform_action_names(action)
        transform_custom_object_data_source_in_action(action)
      end
      result_hash[:rule_data][:action_data][:action] = actions
    end

    def transform_conditions(result_hash)
      condition_data = result_hash.dig(:rule_data, :condition_data, :all) || result_hash.dig(:rule_data, :condition_data, :any)
      return result_hash if condition_data.blank?
      condition_data.each do |condition|
        transform_custom_field_value(condition)
        transform_custom_field_name(condition)
        transform_custom_object_data_source_in_condition(condition)
      end
      result_hash
    end

    def transform_custom_object_data_source_in_condition(condition)
      ds = condition[:data_source].to_s
      is_lookup = %w(custom_lookup custom_multi_lookup custom_lookup_bigint).include?(condition[:field_type]) && %w[ticket change service_request current_entity].include?(condition[:evaluate_on])

      return unless is_lookup && ds.starts_with?('bo_')

      bo_api_name = transform_custom_object_data_source(ds, condition)
      condition[:bo_api_name] = bo_api_name if bo_api_name.present?
    end

    def transform_custom_object_data_source_in_action(action)
      ds = action[:data_source].to_s
      return unless ds.starts_with?('bo_')
      bo_api_name = transform_custom_object_data_source(ds, action)
      action[:bo_api_name] = bo_api_name if bo_api_name.present?
    end

    def transform_custom_object_data_source(data_source, context)
      bo_id = data_source[3..-1].to_i
      bo = Account.current.business_objects.find_by(id: bo_id)
      if bo.present?
        bo_api_name = construct_dependency(bo, bo_id, :BusinessObjectConfiguration)
        Rails.logger.info('message = Custom Object data source in Business Rule resolved to blank api_name '\
          "| api_name = #{bo_api_name.inspect} | context = #{context.inspect}") if bo_api_name.blank?
        bo_api_name
      else
        Rails.logger.info("message = Invalid Custom Object data source in Business Rule | context = #{context.inspect}")
        nil
      end
    end

    def transform_action_names(action_data)
      values = action_data[:name]
      values.map! { |val| field_api_name_type(val) }
      action_data[:name] = values
      action_data
    end

    def transform_nested_field_name(action_data)
      return action_data if action_data[:nested_levels].blank?
      nested_fields_api_name = fields_list.select { |field| field.name.in?(action_data[:nested_levels]) }.collect(&:entity_api_name)
      return action_data if nested_fields_api_name.blank?
      action_data[:nested_levels] = nested_fields_api_name
      action_data
    end

    def transform_action_values(action_data)
      return action_data if action_data[:values].blank?
      field_values = action_data[:values]
      if field_values[0].is_a?(Hash)
        transform_nested_action_values(action_data)
      else
        field_name = action_data[:data_source] || action_data[:name][0]
        action_data[:values] = transform_value(field_name.to_sym, field_values)
      end
      action_data
    end

    def transform_nested_action_values(action_data)
      field_name = action_data[:name][0]
      field = fields_list.detect { |field| field.name.eql?(field_name) }
      construct_dependency(field ,field_name, field_module_type)
      return action_data if field.blank?
      if field.category_field?
        self.nested_choice_type = 'category'
        action_data[:values] = transform_category_options(action_data[:values], Account.current.category_picklist_values)
      else
        self.nested_choice_type = 'custom_nested_field'
        action_data[:values] = transform_nested_options(action_data[:values], field.picklist_values)
      end
      action_data
    end

    def transform_nested_options(nested_choices, picklists, level = 1)
      return nested_choices if level > 3
      nested_choices.each do |nested_choice|
        picklist = picklists.detect { |choice| choice.display_id.eql?(nested_choice[:display_id]) }
        api_name = construct_dependency(picklist, nested_choice[:display_id], nested_choice_module_type)
        next if picklist.blank?
        nested_choice[:display_id] = api_name
        nested_choice[:nested_options] = transform_nested_options(nested_choice[:nested_options], picklist.picklist_values, level + 1) if nested_choice[:nested_options].present?
      end
      nested_choices
   end

    def transform_category_options(nested_choices, picklists, level = 1)
      return nested_choices if level > 3
      nested_choices.each do |nested_choice|
        picklist = picklists.detect { |choice| choice.display_id.eql?(nested_choice[:display_id]) }
        api_name = construct_dependency(picklist, nested_choice[:display_id], nested_choice_module_type)
        next if picklist.blank?
        nested_choice[:display_id] = api_name
        nested_choice[:nested_options] = transform_category_options(nested_choice[:nested_options], picklist.sub_picklist_values, level + 1) if nested_choice[:nested_options].present?
      end
      nested_choices
    end

    def transform_custom_field_name(condition_data)
      field_type = condition_data[:evaluate_on].to_sym
      condition_data[:name] = field_api_name(condition_data[:name], field_type)
      condition_data
    end

    # Need or in return to handle case like {"name": "group_ids", "value": ["51", "52"], "operator": "includes", "evaluate_on": "current_user"}
    def field_api_name(field_name, field_type = :ticket)
      fields = fields_based_on_type(field_type)
      field = fields.detect { |field| field.name.eql?(field_name) }
      construct_dependency(field, field_name, field_module_type(field_type))
    end

    # Need to revisit
    def field_api_name_type(field_name)
      fields = fields_based_on_type(field_type)
      field = fields.detect { |field| field.name.eql?(field_name) }
      field_class = field&.class&.name
      f_type = field_type(field_class)
      { name: construct_dependency(field, field_name, field_module_type(f_type)), type: f_type }
    end

    def transform_custom_field_value(condition)
      field_value = condition[:value]
      return condition if field_value.blank?
      field_name = (condition[:data_source] || condition[:name]).to_sym
      if condition[:placeholder]
        condition[:value] = transform_placeholder_value(field_value)
      else
        condition[:value] = transform_value(field_name, field_value, :condition, condition[:evaluate_on])
      end
      condition
    end

    def transform_placeholder_value(field_value)
      type, f_name = field_value.split('.')
      value = field_api_name(f_name, type)
      "#{type}.#{value}"
    end

    def transform_value(field_name, field_value, type = :action, evaluate_on = nil)
      if field_value.is_a?(Array)
        field_value.map! { |val| transform_value_to_api_name(field_name, val, type, evaluate_on) }
      elsif field_value.present?
        field_value = transform_value_to_api_name(field_name, field_value, type, evaluate_on)
      end
      field_value
    end

    def transform_value_to_api_name(field_name, field_value, type, evaluate_on)
      case field_name
      when :source
        transform_source_value(field_value)
      when :status
        transform_status_value(field_value)
      when :workspace_id, :workspace_ids
        transform_workspace(field_value)
      when *BusinessRules::Constants::LOOKUP_CLASS_MAPPER.keys
        field_name = transform_field_name(field_name, evaluate_on)
        transform_lookup_value(field_name, field_value)
      when ->(name) { fields_list.any? { |field| field.name.eql?(name.to_s) } }
        transform_field_value(field_name, field_value, type)
      when *BusinessRules::Constants::ITAM_LOOKUP_CLASS_MAPPER.keys
        field_name = transform_field_name(field_name, evaluate_on)
        construct_remote_dependency_config(field_name, field_value)
      else
        field_value
      end
    end

    def transform_workspace(field_value)
      workspace = Account.current.workspaces_from_cache_by_display_ids[field_value.to_i]
      construct_dependency(workspace, field_value, :WorkspaceConfiguration)
    end

    # overridden
    def transform_field_name(field_name, _evaluate_on)
      field_name
    end

    # overridden
    def transform_source_value(field_value)

    end

    # overridden
    def transform_status_value(field_value)

    end

    def transform_lookup_value(field_name, field_value)
      class_name = BusinessRules::Constants::LOOKUP_CLASS_MAPPER[field_name].to_s
      class_obj = ActiveRecord::Base.const_get(class_name)
      lookup_object = class_obj.find_by(id: field_value)
      construct_dependency(lookup_object, field_value, class_obj.new.safe_send(:configuration_name))
    end

    def transform_field_value(field_name, field_value, type)
      field = fields_list.detect { |field| field.name.eql?(field_name.to_s) }
      return field_value unless field && (field.field_type.eql?('custom_multi_select_dropdown') || field.field_type.eql?('custom_dropdown'))
      column = choice_column(field, type)
      matched_picklist = field.picklist_values.detect { |choice| choice.safe_send(column).to_s.eql?(field_value.to_s) }
      construct_dependency(matched_picklist, field_value, field_choice_module_type)
    end

    # overridden
    def field_type(_type = nil)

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

    # overidden
    def choice_column(_field, _type)
      :display_id
    end
  end
end
