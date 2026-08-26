# frozen_string_literal: true
# This file is used for SLA/OLa/BH in configuration to change api_name to name/value as they share common structure

module InstanceManagement
  module Modules
    module Concerns
      module BaseConditionConfigurationConcern
        extend ActiveSupport::Concern
        attr_accessor :evaluate_on

        MODULE_LIST = %i(ticket change problem release)
        CUSTOM_FIELD_FOR_COL_NAME = %w[custom_multi_select_dropdown custom_lookup custom_multi_lookup]

        def resolve_conditions(model_hash)
          return model_hash if model_hash[:conditions].blank?
          resolve_condition_data(model_hash[:conditions])
          model_hash
        end

        def resolve_condition_data(condition_data)
          condition_data.each do |_key, conditions|
            conditions.each do |condition|
              self.evaluate_on = condition[:evaluate_on]
              resolve_custom_field_name(condition)
              resolve_custom_field_value(condition)

              next if condition[:subcondition_data].blank?
              condition[:subcondition_data] = resolve_condition_data(condition[:subcondition_data])
            end
          end
        end

        def resolve_custom_object_data_source(condition, **options)
          bo_api_name = condition.delete(:bo_api_name)
          return unless %w(custom_lookup custom_multi_lookup).include?(condition[:field_type]) && bo_api_name.present?
          bo_id = resolve(:BusinessObjectConfiguration, bo_api_name, (options[:resolve_options] || {}))
          if bo_id.present?
            condition[:data_source] = "bo_#{bo_id}"
          else
            Rails.logger.info('message = Custom Object data source api_name in SLA/OLA condition resolved to blank ID '\
              "| api_name = #{bo_api_name.inspect} | ID = #{bo_id.inspect} | condition = #{condition.inspect}")
          end
        end

        def resolve_custom_field_name(condition)
          field_id = resolve(field_module_type, condition[:name])
          return condition if field_id.blank?

          field = fields_list.detect { |field| field.id.eql?(field_id) }

          if field.blank? && field_id.is_a?(String)
            condition[:name] = field_id
          elsif condition[:field_type].in?(CUSTOM_FIELD_FOR_COL_NAME)
              condition[:name] = field_column_name(field)
          else
            condition[:name] = field.name || condition[:name]
          end
          condition
        end

        def resolve_custom_field_value(condition)
          if condition[:value].is_a?(Array)
            condition[:value].map! { |val| resolve_field_value(condition, val) }
          elsif condition[:value].present?
            condition[:value] = resolve_field_value(condition, condition[:value])
          end
          condition
        end

        def resolve_field_value(condition, field_value)
          if condition[:field_type].eql?('custom_multi_select_dropdown')
            field = fields_list.detect { |field| field_column_name(field).eql?(condition[:name]) }
            fetch_picklist(field, field_value, :display_id)
          elsif condition[:field_type].eql?('custom_dropdown') && !BaseLevelAgreement::LOOKUP_CLASS_MAPPER.key?(condition[:name].to_sym)
            field = fields_list.detect { |field| field.name.eql?(condition[:name]) }
            fetch_picklist(field, field_value, :value)
          else
            cond_field = fields_list.detect { |field| field.name.eql?(condition[:name]) }
            return resolve_ticket_type_value(cond_field, field_value) if cond_field.respond_to?(:ticket_type_field?) && cond_field.ticket_type_field?
          
            resolve_lookup_value(condition, field_value)
          end
        end

        def resolve_ticket_type_value(field, field_value)
          return field_value unless workspace_config_migration?
          ticket_types = Workspace.current.ticket_types_from_cache.collect(&:value)
          field_value.in?(ticket_types) ? field_value : ticket_types.first
        end

        def resolve_lookup_value(condition, field_value)
          return field_value if field_value.blank?
          field_name = (condition[:data_source] || condition[:name]).to_sym
          return field_value unless BaseLevelAgreement::LOOKUP_CLASS_MAPPER.key?(field_name)
          if field_name.eql?(:source)
            transform_source_value(field_value)
          elsif field_name.eql?(:workspace_id)
            resolved_value = with_error_handling(:workspace_not_present) { resolve(:WorkspaceConfiguration, field_value) }
            Account.current.workspaces_from_cache.detect { |ws| ws.id == resolved_value }&.display_id || resolved_value
          else
            model_class = ActiveRecord::Base.const_get(BaseLevelAgreement::LOOKUP_CLASS_MAPPER[field_name].to_s)
            resolve(model_class.new.safe_send(:configuration_name), field_value)&.to_s
          end
        end

        # overridden
        def field_type
          :ticket
        end

        # overridden
        def fields_list
          Workspace.current.all_ticket_fields_from_cache
        end

        # overridden
        def field_column_name(field)
          field.prefered_ff_col
        end

        def resolve_agent_api_name(user_api_name)
          BaseLevelAgreement::USER_PLACE_HOLDER.value?(user_api_name) ? user_api_name : resolve(:UserConfiguration, user_api_name)
        end

        def fetch_picklist(field, field_value, fetch_type)
          picklist_val = nil
          picklist_id = resolve(field_choice_module_type, field_value)
          if MODULE_LIST.include?(evaluate_on&.to_sym) && field.present?
            matching_choice = field.picklist_values.detect { |choice| choice.safe_send(:entity_api_name).to_s.eql?(field_value.to_s) }
            return picklist_id.to_s if matching_choice.blank?
            matching_choice.safe_send(fetch_type).to_s
          else
            picklist_id
          end
        end

        def field_module_type
          fields_list.first.safe_send(:configuration_name)
        end

        # overridden
        def field_choice_module_type
        end

        # overridden
        def transform_source_value(field_value)
          Account.current.ticket_sources_from_cache.detect { |source| source.api_name.eql?(field_value) }&.choice_id || field_value
        end
      end
    end
  end
end
