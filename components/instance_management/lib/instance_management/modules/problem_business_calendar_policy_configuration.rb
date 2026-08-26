# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ProblemBusinessCalendarPolicyConfiguration < InstanceManagement::Modules::ChangeBusinessCalendarPolicyConfiguration
      def field_type
        :problem
      end

      alias :module_name :field_type

      def fields_list
        Workspace.current.all_problem_fields_from_cache
      end

      def field_module_type
        :ProblemFieldConfiguration
      end
    end
  end
end
