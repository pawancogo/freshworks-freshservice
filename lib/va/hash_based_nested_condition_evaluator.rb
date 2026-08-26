# frozen_string_literal: true

module Va
  class HashBasedNestedConditionEvaluator < RuleEngine::NestedCondition
    private

    def condition_evaluator_class
      Va::HashBasedConditionEvaluator
    end
  end
end
