# frozen_string_literal: true

module InstanceManagement
  module Modules
    class TicketEventWorkflowConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::WorkflowImportConcern

      def module_name
        :ticket
      end

      def module_fields_list
        Workspace.current.all_ticket_fields_from_cache
      end

      def field_module_type
        user_fields? ? :UserFieldConfiguration : :TicketFieldConfiguration
      end

      def field_choice_module_type
        user_fields? ? :ContactFieldChoiceConfiguration : :TicketPicklistConfiguration
      end
    end
  end
end
