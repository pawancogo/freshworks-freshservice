# frozen_string_literal: true

module InstanceManagement
  module Modules
    class TicketBusinessRuleConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::BusinessRuleImportConcern

      def field_type
        :ticket
      end
      alias :module_name :field_type

      def fields_list
        Workspace.current.all_ticket_fields_from_cache
      end

      def field_column_name(field)
        field.prefered_ff_col
      end

      def fields_based_on_type(field_type = :ticket)
        field_type.eql?(:current_user) ? Account.current.contact_form.contact_fields_from_cache : Workspace.current.all_ticket_fields_from_cache
      end

      def field_module_type(field_type = :ticket)
        if [:current_user, :requester, :requested_for].include?(field_type.to_sym)
          :UserFieldConfiguration
        else
          :TicketFieldConfiguration
        end
      end

      def resolve_source_value(field_value)
        Account.current.ticket_sources_from_cache.detect { |source| source.api_name.eql?(field_value) }&.choice_id || field_value
      end

      def resolve_status_value(field_value)
        Account.current.ticket_statuses.detect { |status| status.api_name.eql?(field_value) }&.status_id || field_value
      end

      def field_choice_module_type
        :TicketPicklistConfiguration
      end

      def nested_choice_module_type
        (nested_choice_type.present? && nested_choice_type.eql?('category')) ? 'ItilSharedPicklistConfiguration' : 'TicketPicklistConfiguration'
      end

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/business_rules/#{model.id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/business_rules"
      end
    end
  end
end
