# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Concerns
      module StateFlowImportConcern
        extend ActiveSupport::Concern
        include InstanceManagement::Modules::Concerns::BaseConditionConfigurationConcern

        def resolve_columns(model_hash, stateflow_type)
          # resolve_condition_data(model_hash)
          resolve_state_list(model_hash)
          resolve_state_properties(model_hash)
          resolve_existing_cols(model_hash, stateflow_type)
        end

        def build_state_transitions(transition_attributes, stateflow)
          transitions = stateflow.state_transitions
          transition_attributes.each do |trans_attr|
            trans = transitions.find_or_initialize_by({})
            resolve_states(trans_attr)
            resolve_entry_criteria(trans_attr)
            trans_attr[:account_id] = Account.current.id
            trans.assign_attributes(trans_attr)
          end
        end

        def resolve_condition_data(model_hash)
          model_hash[:condition_data]&.each do |condition|
            status_id = change_statuses_by_api_name[condition[:value]]
            condition[:value] = status_id if status_id
          end
        end

        def resolve_state_list(model_hash)
          model_hash[:state_list] = change_statuses_by_api_name.values_at(*model_hash[:state_list])
        end

        def resolve_state_properties(model_hash)
          return unless model_hash[:state_properties]

          transformed_state_properties = model_hash[:state_properties]&.map do |_, configs|
            transformed_configs = {}

            configs.each do |status_api_name, field_api_names|
              new_status_api_name = change_statuses_by_api_name[status_api_name.to_s] || status_api_name
              new_field_api_names = resolve_field_api_names(field_api_names)
              transformed_configs[new_status_api_name] = new_field_api_names
            end

            [_, transformed_configs]
          end.to_h

          model_hash[:state_properties] = transformed_state_properties
        end

        def resolve_existing_cols(model_hash, stateflow_type)
          model_hash[:last_updated_user_id] = resolve(:UserConfiguration, model_hash.delete(:last_updated_user), save_partially_completed: true) if model_hash[:last_updated_user]
          return model_hash if stateflow_type == :base
          model_hash[:parent_id] = scoper.find_by(api_name: model_hash[:parent_id])&.id || resolve(:StateFlowConfiguration, model_hash[:parent_id])
        end

        def resolve_states(trans_attr)
          trans_attr[:from_state] = change_statuses_by_api_name[trans_attr[:from_state]]
          trans_attr[:to_state] = change_statuses_by_api_name[trans_attr[:to_state]]
        end

        def resolve_entry_criteria(trans_attr)
          trans_attr[:entry_criteria]&.each do |conditions|
            if conditions.key?(:fields)
              conditions[:fields] = conditions[:fields].transform_values { |cond| resolve_condition(cond) }
              conditions[:fields].transform_keys! { |key| field_id_for_key(key.to_s) }
            else
              resolve_condition(conditions, true) if !conditions[:name].in?(['approval_status', 'itil_tasks::status'])
            end
          end
        end

        def resolve_condition(condition, change_planning = false)
          resolve_custom_field_name(condition, change_planning)
          resolve_custom_field_value(condition)
        end

        def resolve_custom_field_name(condition, change_planning = false)
          field_mod_type = change_planning ? :ChangeAnalysisFieldConfiguration : :ChangeFieldConfiguration
          field_id = resolve(field_mod_type, condition[:name])
          return condition if field_id.blank?

          field = fields_list.detect { |field| field.id.eql?(field_id) }

          if field.blank? && field_id.is_a?(String)
            condition[:name] = field_id
          elsif condition[:field_type].in?(InstanceManagement::Modules::Concerns::BaseConditionConfigurationConcern::CUSTOM_FIELD_FOR_COL_NAME)
            condition[:name] = field_column_name(field)
          else
            condition[:name] = field.name || condition[:name]
          end
          condition
        end

        def field_id_for_key(key)
          resolve(field_config_module, key)
        end

        def resolve_field_api_names(field_api_names)
          field_ids = []
          change_fields = fields_list.index_by(&:api_name)

          field_api_names.each do |f_name|
            field_ids << resolve(field_config_module, f_name)
          end
          field_ids
        end

        def fields_list
          Itil::CustomFormField.all_change_fields.where(workspace_id: Workspace.current.workspace_condition)
        end

        def field_type
          :change
        end

        def field_config_module
          :ChangeFieldConfiguration
        end

        def change_statuses_by_api_name
          Itil::Status.status_api_names_by_id(Account.current, 'change').invert
        end
      end
    end
  end
end
