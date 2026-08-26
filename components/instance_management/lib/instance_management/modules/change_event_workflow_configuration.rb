# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ChangeEventWorkflowConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::WorkflowImportConcern

      DEFAULT_VALUE = %w(-- 0)

      def module_name
        :change
      end

      def field_column_name(field)
        return field.name if customizable_default_field(field.name)
        field.column_name
      end

      def resolve_status_value(field_value)
        return field_value if field_value.in?(DEFAULT_VALUE)
        resolved_value = resolve(status_field_configuration, field_value)
        if resolved_value
          status_values.find { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
        else
          status_values.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
        end
      end

      def module_fields_list
        Workspace.current.all_change_fields_from_cache
      end

      def field_module_type
        user_fields? ? :UserFieldConfiguration : :ChangeFieldConfiguration
      end

      def field_choice_module_type
        user_fields? ? :ContactFieldChoiceConfiguration : :ChangePicklistConfiguration
      end

      def status_values
        case evaluate_on.to_s
        when 'associated_tickets'
          Account.current.ticket_statuses
        when 'associated_problems'
          Account.current.problem_statuses
        else
          Account.current.change_statuses
        end
      end

      def status_field_configuration
        case evaluate_on.to_s
        when 'associated_tickets'
          :TicketStatusChoiceConfiguration
        when 'associated_problems'
          :ProblemFieldStatusConfiguration
        else
          :ChangeFieldStatusConfiguration
        end
      end
    end
  end
end
