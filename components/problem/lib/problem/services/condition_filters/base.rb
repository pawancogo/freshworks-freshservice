# frozen_string_literal: true
module Problem
  module Services
    module ConditionFilters
      class Base < Shared::Services::ConditionFilters::ItilModules
        def initialize(workspace: ::Workspace.current)
          @workspace = workspace
          super()
        end

        def conditions_data
          load_conditions
          @module_data
        end

        private

        def module_name
          :problem
        end

        def fields_in_module
          @workspace.problem_fields_from_cache
        end

        def meta_fields_present?
          true
        end

        def meta_fields_detailed_info
          Problem::Services::ConditionFilters::FieldsData::Constants.problem_analysis_solution_fields.each do |field|
            push_field_info_to_choices(field)
          end
          workspace_meta_info
        end

        def filtered_workspace_choices
          @workspace_interface.workspace_choices_for_business_rules(filter_type: :non_business_workspaces)
        end
      end
    end
  end
end
