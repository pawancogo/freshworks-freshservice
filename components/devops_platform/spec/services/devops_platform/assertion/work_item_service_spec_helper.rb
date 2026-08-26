# frozen_string_literal: true
module DevopsPlatform
  module Assertion
    module WorkItemServiceSpecHelper
      WORKFLOW_SUBCONDITION_RAW_DATA =
        {
          evaluate_on: 'work_item',
          name: 'wk_project',
          parent_value: '',
          multilevel_key: 'Work Item Fields',
          multilevel_label: 'Work Item Fields.Project Name',
          operator: 'is',
          value: 'testProject',
          aggregate_condition: '4',
          subconditions: {
            all: [
              {
                name: 'wk_title',
                operator: 'contains',
                value: 'sample',
                evaluate_on: 'work_item',
                multilevel_key: 'Work Item Fields',
                multilevel_label: 'Work Item Fields.title'
              },
              {
                name: 'wk_type',
                operator: 'is_not',
                value: 'Epic',
                evaluate_on: 'work_item',
                multilevel_key: 'Work Item Fields',
                multilevel_label: 'Work Item Fields.type'
              }
            ]
          }
        }

      WORKFLOW_SUBCONDITION_DATA_REFINED_FOR_DEVOPS =
        {
          "aggregator": 'specific',
          "condition": {
            "operator": 'and',
            "condition_list": [
              {
                "operand": 'parentEntity.entityNames',
                "value": '%#testProject',
                "operator": 'like'
              },
              {
                "operand": 'title',
                "value": '%sample%',
                "operator": 'like'
              },
              {
                "operand": 'workitemType',
                "value": 'Epic',
                "operator": 'notEqual'
              }
            ]
          },
          "associated_entity": {
            "type": 'change',
            "id": 3
          }
        }

      def get_work_item_workflow_subcondition_data_refined_for_devops(entity_object)
        WORKFLOW_SUBCONDITION_DATA_REFINED_FOR_DEVOPS.dup.tap do |data|
          data[:associated_entity][:id] = entity_object.id
        end.to_json
      end
    end
  end
end
