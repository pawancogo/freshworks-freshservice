# frozen_string_literal: true
# require_relative '../../performed_actions_map'

module ItilBusinessRule
  module Services
    module ExecutorConfigs
      class RulesProcessor
        KEYS = {
          ember_api: {
            validation_key: 'is_validation',
            reversal_key: 'is_reversible',
            actions_array_key_chain: %w(action_data action)
          },
          executor: {
            validation_key: :validation,
            reversal_key: :reverse,
            actions_array_key_chain: [:action, "action"]
          }
        }.freeze

        def initialize(rules_list:, condition_evaluator: ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator, ctx: :ember_api)
          @rules_list = rules_list
          @condition_evaluator = condition_evaluator
          @ctx = ctx
        end

        def process_rules
          user_details = Users::Services::PublicInterface.new.user_details_for_business_rules
          p_a_map = performed_actions_map
          handle_overriding_reversals(user_details, p_a_map)
        end

        private

        def handle_overriding_reversals(user_details, p_a_map)
          @rules_list.map do |rule|
            condition_data = rule.dig('condition_data', 'all') || rule.dig('condition_data', 'any') || rule.dig(:condition, 'all') || rule.dig(:condition, 'any')
            @condition_evaluator.new(user_details: user_details, condition_data: condition_data).handle_restricted_user_fields
            if !rule[KEYS[@ctx][:validation_key]] && rule[KEYS[@ctx][:reversal_key]]
              virtual_rule_with_reversal = rule.deep_dup
              virtual_rule_without_reversal = rule.deep_dup
              virtual_rule_with_reversal.dig(*KEYS[@ctx][:actions_array_key_chain]).each do |a|
                a['name'] = a['name'] - p_a_map.value(a['property']) if p_a_map.key?(a['property'])
                a['execute_on'].slice!(*a['name']) if a['execute_on'].present?
              end
              add_to_performed_actions(p_a_map, virtual_rule_with_reversal)
              virtual_rule_without_reversal[KEYS[@ctx][:reversal_key]] = false
              [virtual_rule_with_reversal, virtual_rule_without_reversal]
            else
              rule
            end
          end.tap(&:flatten!)
        end

        def add_to_performed_actions(map, rule)
          rule.dig(*KEYS[@ctx][:actions_array_key_chain]).each do |a|
            map.add(a['property'], a['name'])
          end
          nil
        end

        def performed_actions_map
          ItilBusinessRule::Services::PerformedActionsMap.new
        end
      end
    end
  end
end
