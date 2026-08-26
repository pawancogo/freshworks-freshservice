# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ProblemEventWorkflowConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::WorkflowImportConcern

      def module_name
        :problem
      end

      def field_column_name(field)
        field.column_name
      end

      def resolve_status_value(field_value)
        status_values.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
      end

      def module_fields_list
        Workspace.current.all_problem_fields_from_cache
      end

      def field_module_type
        :ProblemFieldConfiguration
      end

      def field_choice_module_type
        :ProblemPicklistConfiguration
      end

      def status_values
        evaluate_on.eql?('associated_tickets') ? Account.current.ticket_statuses : Account.current.problem_statuses
      end
    end
  end
end
