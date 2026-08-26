# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ReleaseEventWorkflowConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::WorkflowImportConcern

      def module_name
        :release
      end

      def field_column_name(field)
        field.column_name
      end

      def resolve_status_value(field_value)
        status_values.detect { |status| status.api_name.eql?(field_value.to_s) }&.status_id || field_value
      end

      def module_fields_list
        Workspace.current.all_release_fields_from_cache
      end

      def field_module_type
        :ReleaseFieldConfiguration
      end

      def field_choice_module_type
        :ReleasePicklistConfiguration
      end

      def status_values
        evaluate_on.eql?('associated_changes') ? Account.current.change_statuses : Account.current.release_statuses
      end
    end
  end
end
