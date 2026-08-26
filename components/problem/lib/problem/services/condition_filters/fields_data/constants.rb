# frozen_string_literal: true
module Problem
  module Services
    module ConditionFilters
      module FieldsData
        module Constants
          def self.problem_analysis_solution_fields
            [
              {
                name: 'solution', label: I18n.t('problem_fields.fields.permanent'), field_type: 'no_value', dom_type: 'html_paragraph', module_name: 'problem', choices: {}
              },
              {
                name: 'workaround', label: I18n.t('problem_fields.fields.workaround'), field_type: 'no_value', dom_type: 'html_paragraph', module_name: 'problem', choices: {}
              },
              {
                name: 'problem_impact', label: I18n.t('problem_fields.fields.impact_analysis'), field_type: 'no_value', dom_type: 'html_paragraph', module_name: 'problem', choices: {}
              },
              {
                name: 'problem_symptom', label: I18n.t('problem_fields.fields.symptom_analysis'), field_type: 'no_value', dom_type: 'html_paragraph', module_name: 'problem', choices: {}
              },
              {
                name: 'problem_cause', label: I18n.t('problem_fields.fields.cause_analysis'), field_type: 'no_value', dom_type: 'html_paragraph', module_name: 'problem', choices: {}
              }
            ].freeze
          end
        end
      end
    end
  end
end
