# frozen_string_literal: true
module Admin
  module VaRulesWsConditionEvaluator
    CLIENT = 'client'.freeze
    WORKSPACE = 'workspace'.freeze
    def evaluate_workspace_conditions!(rule)
      workspace_conditions = prepare_conditions(rule.filter_data)
      return true if workspace_conditions.empty?

      rule.filter_data.reject! { |cond| cond[:evaluate_on] == WORKSPACE }

      evaluate_on = Client.find_by(id: Workspace.current.id)
      conditions_matched = RuleEngine::NestedCondition.new(
        evaluate_on,
        rule.match_type.to_sym
      ).process_block(workspace_conditions)
      conditions_matched ? handle_matched_conditions(rule) : handle_unmatched_conditions(rule)
    end

    private

    def handle_matched_conditions(rule)
      if rule.match_type == RuleEngine::NestedCondition::ANY.to_s
        # For 'any' match_type, modify the filter data to run on all tickets of the current workspace
        set_workspace_filter_only(rule)
      else
        # If matched, for 'all' match_type, return true and process other conditions in supervisor_worker.rb
        # If no other conditions left, then modify the filter data to run on all tickets of the current workspace
        set_workspace_filter_only(rule) if rule.send(:filter_array).empty?
      end

      true
    end

    def handle_unmatched_conditions(rule)
      if rule.match_type == RuleEngine::NestedCondition::ANY.to_s
        # If unmatched, for 'any' match_type, return true and process other conditions in supervisor_worker.rb
        # If no other conditions left, then modify the filter data to run on all tickets of the current workspace
        set_workspace_filter_only(rule) if rule.send(:filter_array).empty?
        true
      else
        # For 'all' match type, if any condition fails, the whole rule fails
        false
      end
    end

    def set_workspace_filter_only(rule)
      rule.filter_data = [
        {
          name: 'workspace_id',
          operator: 'includes_any',
          value: [Workspace.current.display_id],
          evaluate_on: 'ticket'
        }
      ]
    end

    # In MSP, workspace conditions has to be evaluated upfront against
    # the client instance instead of ticket instance.
    def prepare_conditions(conditions)
      conditions.filter_map do |cond|
        next unless cond[:evaluate_on] == WORKSPACE
        cond.merge(evaluate_on: CLIENT)
      end
    end
  end
end
