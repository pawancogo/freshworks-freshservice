# frozen_string_literal: true
module DevopsPlatform
  module Assertion
    module PullRequestServiceSpecHelper
      WORKFLOW_SUBCONDITION_RAW_DATA =
        {
          evaluate_on: 'pull_request',
          name: 'ci_check_status',
          parent_value: '',
          multilevel_key: 'Pull Request Fields',
          multilevel_label: 'Pull Request Fields.CI Check Status',
          operator: 'is',
          value: '1',
          aggregate_condition: '4',
          subconditions: {
            all: [
              {
                name: 'pr_repository',
                operator: 'is',
                value: 'test',
                evaluate_on: 'pull_request',
                multilevel_key: 'Pull Request Fields',
                multilevel_label: 'Pull Request Fields.repository'
              },
              {
                name: 'pr_source_branch',
                operator: 'is',
                value: 'blah1',
                evaluate_on: 'pull_request',
                multilevel_key: 'Pull Request Fields',
                multilevel_label: 'Pull Request Fields.source_branch'
              }
            ]
          }
        }

      WORKFLOW_SUBCONDITION_DATA_REFINED_FOR_DEVOPS =
        {
          aggregator: 'specific',
          condition: {
            operator: :and,
            condition_list: [
              {
                operand: 'ciStatus',
                value: '%succ%',
                operator: 'like'
              },
              {
                operand: 'parentEntity.entityNames',
                value: '%#test',
                operator: 'like'
              },
              {
                operator: :or,
                condition_list: [
                  {
                    operand: 'sourceBranch',
                    operator: 'like',
                    value: '%/blah1'
                  },
                  {
                    operand: 'sourceBranch',
                    operator: 'equal',
                    value: 'blah1'
                  }
                ]
              }
            ]
          },
          associated_entity: {
            type: 'change',
            id: 4
          }
        }

      def get_pull_request_workflow_subcondition_data_refined_for_devops(entity_object)
        WORKFLOW_SUBCONDITION_DATA_REFINED_FOR_DEVOPS.dup.tap do |data|
          data[:associated_entity][:id] = entity_object.id
        end.to_json
      end
    end
  end
end
