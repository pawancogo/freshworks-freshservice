# frozen_string_literal: true
module Problem
  module FormService
    class DefaultFieldsTemplateBuilder < Itil::FormFields::DefaultFieldsTemplateBuilder
      def default_fields_list
        [
          workspace_field,
          subject_field,
          impact_field,
          category_field,
          description_field,
          requester_field,
          status_field,
          priority_field,
          group_field,
          agent_field,
          department_field,
          planned_start_date_field,
          planned_end_date_field,
          planned_effort_field
        ]
      end

      def default_fields_config_override
        @default_fields_config_override ||= {
          workspace_id: {
            position: 1,
          },
          requester: {
            position: 2,
            description: 'Problem Requester'
          },
          subject: {
            position: 3,
            label: 'Title',
            description: 'Problem title',
          },
          description: {
            position: 4,
            description: 'Problem description',
          },
          status: {
            position: 5,
            description: 'Problem status',
            choices: ::Problem::Field::StatusFieldDefaultChoiceProvider.new.choices
          },
          priority: {
            position: 6,
            description: 'Problem Priority',
            choices: ::Problem::Field::PriorityFieldDefaultChoiceProvider.new(overriden_field: @overriden_fields['priority']).choices
          },
          impact: {
            position: 7,
            description: 'Problem Impact',
            choices: ::Problem::Field::ImpactFieldDefaultChoiceProvider.new(overriden_field: @overriden_fields['impact']).choices
          },
          group: {
            position: 8,
            label: 'Problem Group',
            description: 'Problem Group',
            api_name: 'problem_group'
          },
          agent: {
            position: 9,
            description: 'Problem Owner'
          },
          department: {
            position: 10,
            description: 'Select the department, the problem belongs to.'
          },
          category: {
            position: 11,
            description: 'Problem Category'
          },
          sub_category: {
            description: 'Problem Sub-Category'
          },
          item_category: {
            description: 'Problem Item'
          },
          planned_start_date: {
            position: 12,
            visible: wlm_config_enabled?
          },
          planned_end_date: {
            position: 13,
            visible: wlm_config_enabled?
          },
          planned_effort: {
            position: 14,
            visible: wlm_config_enabled?
          }
        }
      end

      def wlm_config_enabled?
        @wlm_config_enabled ||= begin
          if Account.current.get_wlm_config[:enabled]
            true
          else
            wlm_config = Account.current.configs.find_by(config_type: ::Config::TYPES[:workload_management]).try(:config)
            wlm_config && wlm_config[:enabled]
          end
        end
      end
    end
  end
end
