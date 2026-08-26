# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ChangeSlaPolicyConfiguration < InstanceManagement::Modules::TicketSlaPolicyConfiguration
      def field_type
        :change
      end
      alias :module_name :field_type

      def fields_list
        Workspace.current.all_change_fields_from_cache
      end

      def field_column_name(field)
        field.column_name
      end

      def field_module_type
        :ChangeFieldConfiguration
      end

      def field_choice_module_type
        :ChangePicklistConfiguration
      end

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/change_sla_policies/#{model.id}/edit"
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
    end
  end
end
