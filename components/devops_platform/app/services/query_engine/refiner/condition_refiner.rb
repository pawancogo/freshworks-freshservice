# frozen_string_literal: true
module QueryEngine
  module Refiner
    module ConditionRefiner
      OPERAND_SOURCE_BRANCH = 'sourceBranch'
      OPERAND_TARGET_BRANCH = 'targetBranch'
      BRANCH_OPERANDS = [OPERAND_SOURCE_BRANCH, OPERAND_TARGET_BRANCH].freeze
      OPERAND_PARENT_ENTITY_NAME = 'parentEntity.entityNames'
      OPERAND_CI_STATUS = 'ciStatus'
      SPECIAL_OPERANDS = [OPERAND_PARENT_ENTITY_NAME, OPERAND_CI_STATUS]
      # since github has status value as success and azure have succeeded , similarly for fail case we have failure for github and failed for azure
      # https://docs.github.com/en/rest/commits/statuses?apiVersion=2022-11-28#get-the-combined-status-for-a-specific-reference - github
      # https://learn.microsoft.com/en-us/rest/api/azure/devops/git/pull-request-statuses/create?view=azure-devops-rest-7.1&tabs=HTTP#gitstatusstate - azure
      # hence we are using common infix
      CI_CHECK_VALUE_MAPPER = { '1': 'succ', '2': 'fail' }.with_indifferent_access

      def self.refine_conditions(conditions)
        conditions.each do |condition|
          refine_condition(condition)
          modify_condition_list_for_empty_checks(condition)
          modify_condition_list_for_branch_checks(condition)
        end
      end

      def self.refine_condition(condition)
        return unless SPECIAL_OPERANDS.include?(condition[:operand])
        condition[:value] = handle_special_value(condition)
        condition[:operator] = condition[:operator].eql?('equal') ? 'like' : 'notLike'
      end

      private

      def self.handle_special_value(condition)
        if condition[:operand].eql?(OPERAND_PARENT_ENTITY_NAME)
          QueryEngine::ValueMapper.get_mapped_value(:ends_with, condition[:value])
        else
          QueryEngine::ValueMapper.get_mapped_value(:contains, CI_CHECK_VALUE_MAPPER[condition[:value]])
        end
      end

      def self.modify_condition_list_for_empty_checks(condition)
        return unless condition[:value].nil?
        condition[:condition_list] = get_wrapped_condition_list_for_empty_checks(condition)
        condition[:operator] = :or
        condition.delete(:value)
        condition.delete(:operand)
      end

      def self.get_wrapped_condition_list_for_empty_checks(condition)
        operator_null = condition[:operator].eql?('equal') ? 'isNull' : 'isNotNull'
        [
          {
            operand: condition[:operand],
            operator: operator_null
          },
          {
            operand: condition[:operand],
            operator:  condition[:operator],
            value: ''
          }
        ]
      end

      def self.modify_condition_list_for_branch_checks(condition)
        return unless BRANCH_OPERANDS.include?(condition[:operand])
        condition[:condition_list] = get_wrapped_condition_list_for_branch_checks(condition)
        condition.delete(:value)
        condition.delete(:operand)
      end

      def self.get_wrapped_condition_list_for_branch_checks(condition)
        if condition[:operator].eql?('equal')
          operator_for_end_with = 'like'
          condition_join_operator = :or
          equality_operator = 'equal'
        else
          operator_for_end_with = 'notLike'
          condition_join_operator = :and
          equality_operator = 'notEqual'
        end
        condition[:operator] = condition_join_operator
        [
          {
            operand: condition[:operand],
            operator: operator_for_end_with,
            value: QueryEngine::ValueMapper.get_mapped_value(:ends_with, "/#{condition[:value]}")
          },
          {
            operand: condition[:operand],
            operator:  equality_operator,
            value: condition[:value]
          }
        ]
      end
    end
  end
end
