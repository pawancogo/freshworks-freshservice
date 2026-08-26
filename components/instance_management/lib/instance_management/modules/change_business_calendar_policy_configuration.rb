# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ChangeBusinessCalendarPolicyConfiguration < InstanceManagement::Modules::TicketBusinessCalendarPolicyConfiguration
      def field_type
        :change
      end
      alias :module_name :field_type

      def fields_list
        Workspace.current.all_change_fields_from_cache
      end

      def field_module_type
        :ChangeFieldConfiguration
      end

      def field_choice_module_type
        :ChangePicklistConfiguration
      end

      def field_column_name(field)
        field.column_name
      end
    end
  end
end
