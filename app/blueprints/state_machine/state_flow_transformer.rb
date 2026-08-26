# frozen_string_literal: true
module StateMachine
  class StateFlowTransformer < InstanceManagementTransformer
    include ::InstanceManagement::BaseConditionTransformationConcern

    def transform(result_hash, object, options = {})
      result_hash.deep_symbolize_keys!
      transform_condition_data(result_hash, object)
      transform_state_list(result_hash, object)
      transform_state_properties(result_hash, object)
    end

    private

    def transform_condition_data(result_hash, object)
      return result_hash if result_hash[:condition_data].blank?
      result_hash[:condition_data].each do |condition|
        next unless condition[:name] == 'change_type'
        change_type_field = fields_list.detect { |c| c.name == condition[:name] }
        construct_dependency(change_type_field, condition[:name], field_config_module)
      end
    end

    def transform_state_list(result_hash, object)
      return result_hash if result_hash[:state_list].blank?
      result_hash[:state_list] = fetch_change_state(result_hash[:state_list])
    end

    def transform_state_properties(result_hash, object)
      return result_hash if object.blank? || object.state_list.blank?

      transformed_state_properties = result_hash[:state_properties]&.map do |_, configs|
        transformed_configs = {}

        configs.each do |status_id, field_ids|
          new_status_id = fetch_change_state(status_id.to_s.to_i) || status_id
          new_field_ids = transform_field_api_names(field_ids)
          transformed_configs[new_status_id] = new_field_ids
        end

        [_, transformed_configs]
      end.to_h

      result_hash[:state_properties] = transformed_state_properties
    end

    def transform_field_api_names(field_ids)
      field_api_names = []
      change_fields = fields_list.index_by(&:id)

      field_ids.each do |field_id|
        if field_id > 0
          field = change_fields[field_id]
          field_api_names << construct_dependency(field, field_id, field_config_module)
        else
          field_api_names << construct_dependency(nil, field_id, field_config_module)
        end
      end
      field_api_names
    end

    def change_statuses
      Itil::Status.status_api_names_by_id(Account.current, 'change')
    end

    def fetch_change_state(values)
      new_values = nil
      status_grouped_by_id = Itil::Status.get_status_from_cache(Account.current, 'change').index_by(&:status_id)
      if values.is_a?(Array)
        new_values = []
        values.each do |v|
          new_values << construct_dependency(status_grouped_by_id[v])
        end
      else
        new_values = construct_dependency(status_grouped_by_id[values])
      end
      new_values
    end

    def field_type
      :change
    end

    def fields_list
      Itil::CustomFormField.all_change_fields.where(workspace_id: Workspace.current.workspace_condition)
    end

    def field_config_module
      :ChangeFieldConfiguration
    end

    def field_column_name(field)
      field.column_name
    end
  end
end
