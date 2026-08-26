# frozen_string_literal: true

module InstanceManagement
  module Modules
    class TicketSlaPolicyConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::BaseConditionConfigurationConcern

      def scoper
        Workspace.current.ws_sla_policies.where(parent_entity: Sla::PolicyConstants::PARENT_ENTITY[module_name]).includes(:sla_details).order(position: :asc)
      end

      def export(model)
        SlaPolicyBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(sla, api_name, model_hash, import_options = {})
        sla ||= scoper.new(api_name: api_name)
        resolve_conditions_api_names(model_hash)
        build_sla_details(model_hash.delete(:sla_details_attributes), sla)
        model_hash.delete(:position) if selective_sync?
        sla.assign_attributes(model_hash)
        sla.skip_new_format_callbacks = true unless old_sla_cond_format?(sla.conditions)
        account_clone? ? Helpdesk::SlaPolicy.acts_as_list_no_update { sla.save! } : sla.save!
        import_result(:completed, sla)
      end

      def find_model_instance(model_class, config, workspace_id)
        Account.current.sla_policies.find_by(workspace_id: workspace_id, api_name: config.entity_api_name, parent_entity: Sla::PolicyConstants::PARENT_ENTITY[module_name])
      end

      private

      def build_sla_details(sla_details_attributes, sla)
        sla_details = sla.sla_details
        sla_details_by_priority = sla_details.index_by(&:priority)
        sla_details_attributes.each do |detail_attr|
          sla_detail = sla_details_by_priority[detail_attr[:priority]]
          sla_detail = sla_details.new(priority: detail_attr[:priority]) if sla_detail.nil?
          sla_detail.assign_attributes(detail_attr)
          sla_detail.save! unless sla_detail.new_record?
        end
        sla
      end

      def resolve_conditions(model_hash)
        return super if old_sla_cond_format?(model_hash[:conditions])
        resolved_conditions = {}

        model_hash[:conditions].each do |key, cond_val|
          if cond_val.is_a?(Hash)
            resolved_conditions[key] = resolve_sla_nested_cond(key, cond_val)
          else
            tmp_cond = {
              name: key,
              value: key.to_s.eql?('requested_parent_catalog_item') ? cond_val[:ids] : cond_val,
              evaluate_on: 'ticket'
            }
            resolve_custom_field_value(tmp_cond)
            resolved_conditions[key] = key.to_s.eql?('requested_parent_catalog_item') ? { ids: tmp_cond[:value] }.with_indifferent_access : tmp_cond[:value]
          end
        end
  
        model_hash[:conditions] = resolved_conditions.with_indifferent_access
        model_hash
      end

      def resolve_conditions_api_names(model_hash)
        resolve_conditions(model_hash)
        resolve_escalations(model_hash)
        model_hash[:conditions] = ActionController::Parameters.new(model_hash[:conditions])
        model_hash
      end

      def resolve_escalations(model_hash)
        return model_hash if model_hash[:escalations].blank?
        resolve_escalation_value(model_hash, :response)
        resolve_escalation_value(model_hash, :resolution)
        model_hash[:escalations] = ActionController::Parameters.new(model_hash[:escalations])
      end

      def resolve_escalation_value(model_hash, escalation_type)
        return model_hash if model_hash[:escalations][escalation_type].blank?
        model_hash[:escalations][escalation_type].each do |_k, v|
          v[:agents_id] = [v[:agents_id].map! { |x| resolve(:UserConfiguration, x) || x }.join(',')] if v[:agents_id].present?
          v[:ag_list] = [v[:ag_list].map! { |x| resolve(:AgentGroupConfiguration, x) || x }.join(',')] if v[:ag_list].present?
        end
        model_hash
      end

      def resolve_condition_data(condition_data)
        condition_data.each do |_key, conditions|
          conditions.each do |condition|
            self.evaluate_on = condition[:evaluate_on]
            resolve_custom_field_name(condition)
            resolve_custom_field_value(condition)
            resolve_custom_object_data_source(condition)

            next if condition[:subcondition_data].blank?
            if ticket_type_subcondition_invalid?(condition)
              condition.delete(:subcondition_data)
            else
              condition[:subcondition_data] = resolve_condition_data(condition[:subcondition_data])
            end
          end
        end
      end

      def ticket_type_subcondition_invalid?(condition)
        workspace_config_migration? && Workspace.current.business_workspace? && condition[:name].eql?('ticket_type')
      end

      def old_sla_cond_format?(conditions)
        conditions.blank? || conditions.key?(:all) || conditions.key?(:any)
      end

      def resolve_sla_nested_cond(key, cond_val)
        tmp_cond = {
          name: key,
          value: cond_val[:value],
          evaluate_on: 'ticket'
        }

        resolved_conditions = { value: tmp_cond[:value], nested_rules: [] }

        resolve_custom_field_value(tmp_cond)
        cond_val[:nested_rules].each do |nested_rule|
          nested_rule[:evaluate_on] = 'ticket'
          resolve_custom_field_value(nested_rule)
          nested_rule.delete(:evaluate_on)
          resolved_conditions[:nested_rules] << nested_rule.with_indifferent_access
        end
        resolved_conditions
      end

      def module_name
        :ticket
      end

      def field_module_type
        :TicketFieldConfiguration
      end

      def field_choice_module_type
        :TicketPicklistConfiguration
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/sla_policies/#{model.id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/sla_policies"
      end
    end
  end
end
