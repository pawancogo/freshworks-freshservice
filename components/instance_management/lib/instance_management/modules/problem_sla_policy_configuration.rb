# frozen_string_literal: true
module InstanceManagement
  module Modules
    class ProblemSlaPolicyConfiguration < InstanceManagement::Modules::ChangeSlaPolicyConfiguration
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

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/problem_sla_policies/#{model.id}/edit"
      end
    end
  end
end
