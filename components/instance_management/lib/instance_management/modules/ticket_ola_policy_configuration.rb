# frozen_string_literal: true

module InstanceManagement
  module Modules
    class TicketOlaPolicyConfiguration < InstanceManagement::Modules::TicketSlaPolicyConfiguration
      include InstanceManagement::Modules::Concerns::BaseConditionConfigurationConcern

      def scoper
        Workspace.current.ws_ola_policies.where(parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP[module_name.to_s]).includes(:ola_details).order(position: :asc)
      end

      def export(model)
        OlaPolicyBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(ola, api_name, model_hash, import_options = {})
        ola ||= scoper.new(api_name: api_name)
        resolve_conditions_api_names(model_hash)
        build_ola_details(model_hash.delete(:ola_details_attributes), ola)
        model_hash.delete(:position) if selective_sync?
        ola.assign_attributes(model_hash)
        account_clone? ? Helpdesk::OlaPolicy.acts_as_list_no_update { ola.save! } : ola.save!
        import_result(:completed, ola)
      end

      def find_model_instance(model_class, config, workspace_id)
        Account.current.ola_policies.find_by(workspace_id: workspace_id, api_name: config.entity_api_name, parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP[module_name.to_s])
      end

      private

      def build_ola_details(ola_details_attributes, ola)
        return if ola_details_attributes.blank?
        ola_detail = ola.ola_details.first
        ola_detail ||= ola.ola_details.find_or_initialize_by(resolution_time: ola_details_attributes.first[:resolution_time])
        ola_detail.assign_attributes(ola_details_attributes.first)
        ola
      end

      def fields_list
        if evaluate_on.eql?('ticket_task_form')
          Task::TaskFormHelper.active_task_form_fields(Account.current, :ticket)
        else
          Workspace.current.all_ticket_fields_from_cache
        end
      end

      def resolve_escalation_value(model_hash, escalation_type)
        return model_hash if model_hash[:escalations][escalation_type].blank?
        model_hash[:escalations][escalation_type].each do |_k, v|
          v[:agents_id].map! { |x| resolve(:UserConfiguration, x) }
          v[:ag_list].map! { |x| resolve(:AgentGroupConfiguration, x) }
        end
        model_hash[:escalations] = ActionController::Parameters.new(model_hash[:escalations])
        model_hash
      end

      def module_name
        :ticket
      end

      def field_choice_module_type
        if evaluate_on.eql?('ticket_task_form')
          'Itil::ItTaskFormFieldChoiceConfiguration'.to_sym
        else
          :TicketPicklistConfiguration
        end
      end

      def field_module_type
        if evaluate_on.eql?('ticket_task_form')
          :TicketTaskFieldConfiguration
        else
          :TicketFieldConfiguration
        end
      end

      def fetch_picklist(field, field_value, fetch_type)
        if evaluate_on.eql?("#{module_name}_task_form")
          field&.choices&.find { |choice| choice.safe_send(:entity_api_name).eql?(field_value) }&.id
        else
          super(field, field_value, fetch_type)
        end
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/ola_policies/#{model.id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/sla_policies"
      end
    end
  end
end
