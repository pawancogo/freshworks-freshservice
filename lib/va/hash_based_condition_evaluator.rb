# frozen_string_literal: true

module Va
  class HashBasedConditionEvaluator < RuleEngine::Condition
    attr_reader :hash_evaluator

    def initialize(rule, evaluate_on_type = nil)
      super(rule, evaluate_on_type)
      @hash_evaluator = true
    end
  end
end
