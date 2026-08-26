# frozen_string_literal: true

module Policy
  module Policies
    class PolicyMatcherService
      DATE_FIELD_OPERATORS = ['is_in_the_range'].freeze

      SCOPER_REGISTRY = {
        [:change, :risk_policy] => :change_risk_policies,
        [:ticket, :xla_policy] => :ticket_xla_policies
      }.freeze

      attr_reader :entity_hash, :workspace, :module_type, :policy_type

      def initialize(entity_hash:, workspace:, module_type:, policy_type:)
        @entity_hash = entity_hash.with_indifferent_access
        @workspace = workspace
        @module_type = module_type.to_sym
        @policy_type = policy_type.to_sym
      end

      def find_matching_policy
        policy = find_in_workspace(workspace)
        return policy if policy
        find_in_workspace(global_workspace)
      end

      private

      def find_in_workspace(workspace)
        policies = load_active_policies(workspace)
        policies.find { |policy| matches?(policy) }
      end

      def load_active_policies(wrk)
        scoper_method = SCOPER_REGISTRY[[module_type, policy_type]]
        raise ArgumentError, "Unsupported module_type: #{module_type}, policy_type: #{policy_type}" unless scoper_method

        wrk.public_send(scoper_method).active.order(position: :asc)
      end

      def global_workspace
        @global_workspace ||= Account.current.global_workspace_from_cache
      end

      def matches?(policy)
        raw_conditions = policy.condition_data
        return false if raw_conditions.blank?

        evaluate_conditions(raw_conditions)
      end

      def evaluate_conditions(raw_conditions)
        conditions = raw_conditions.deep_symbolize_keys
        match_type = conditions.keys.first.to_sym
        parsed_conditions  = parse_date_conditions(conditions[match_type])
        Va::HashBasedNestedConditionEvaluator.new(entity_hash, match_type).process_block(parsed_conditions)
      end

      def parse_date_conditions(conditions)
        conditions.each do |condition_rule|
          next unless DATE_FIELD_OPERATORS.include?(condition_rule[:operator])

          condition_rule[:value] = condition_rule[:value].map(&:to_date)
        end
        conditions
      end
    end
  end
end
