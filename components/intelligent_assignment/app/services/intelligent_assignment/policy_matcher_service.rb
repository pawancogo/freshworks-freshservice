# frozen_string_literal: true
module IntelligentAssignment
  class PolicyMatcherService
    attr_reader :entity, :workspace

    DATE_FIELD_OPERATORS = ['is_in_the_range'].freeze

    def initialize(entity, workspace)
      IntelligentAssignment::EntityWorkspaceValidator.new(workspace: workspace, entity: entity).validate!
      @entity = entity
      @workspace = workspace
    end

    def find_matching_policy
      policies = workspace.assignment_policies.active

      matching_policy = nil
      policies.each do |policy|
        if matches?(policy)
          matching_policy = policy
          break
        end
      end
      matching_policy
    end

    private

    def matches?(policy)
      raw_conditions = policy.condition_data
      return false if empty_conditions?(raw_conditions)
      evaluate_conditions(raw_conditions)
    end

    def empty_conditions?(raw_conditions)
      raw_conditions.empty?
    end

    def evaluate_conditions(raw_conditions)
      conditions = raw_conditions.deep_symbolize_keys
      match_type = conditions.keys.first.to_sym
      parsed_conditions = parse_date_conditions(conditions[match_type])
      IntelligentAssignment::NestedCondition.new(entity, match_type).process_block(parsed_conditions)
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
