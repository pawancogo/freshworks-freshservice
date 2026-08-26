# frozen_string_literal: true
module StateMachine
  class StateTransitionTransformer < StateMachine::StateFlowTransformer
    include ::InstanceManagement::BaseConditionTransformationConcern

    def transform(result_hash, object, options = {})
      result_hash.deep_symbolize_keys!
      transform_states(result_hash, object)
      transform_entry_criteria(result_hash, object)
    end

    private

    def transform_states(result_hash, object)
      result_hash[:from_state] = change_statuses[result_hash[:from_state]]
      result_hash[:to_state] = change_statuses[result_hash[:to_state]]
    end

    def transform_entry_criteria(result_hash, object)
      return result_hash if object.entry_criteria.blank?

      result_hash[:entry_criteria]&.each do |conditions|
        if conditions.key?(:fields)
          conditions[:fields] = conditions[:fields].transform_values { |cond| transform_condition(cond) }
          conditions[:fields].transform_keys! { |key| field_name_for_key(key) }
        else
          transform_condition(conditions, true) if !conditions[:name].in?(['approval_status', 'itil_tasks::status'])
        end
      end
    end

    def field_name_for_key(key)
      field = fields_list.detect { |field| field.id.eql?(key.to_s.to_i) }
      construct_dependency(field, key, field_module_type)
    end

    def field_module_type
      :ChangeFieldConfiguration
    end

    def transform_condition(condition, change_planning = false)
      transform_custom_field_value(condition)
      transform_custom_field_name(condition, change_planning)
    end

    def transform_custom_field_name(condition, change_planning = false)
      field_mod_type = change_planning ? :ChangeAnalysisFieldConfiguration : :ChangeFieldConfiguration
      if condition[:field_type].in?(%w[custom_multi_select_dropdown custom_lookup custom_multi_lookup])
        field = fields_list.detect { |field| field_column_name(field).eql?(condition[:name]) }
        condition[:name] = construct_dependency(field, condition[:name], field_mod_type)
      else
        field = fields_list.detect { |field| field.name.eql?(condition[:name]) }
        condition[:name] = construct_dependency(field, condition[:name], field_mod_type)
      end
      condition
    end
  end
end
