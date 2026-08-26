# frozen_string_literal: true

module IntelligentAssignment
  class NestedCondition < RuleEngine::NestedCondition
    def custom_eval(evaluate_on, key, _type)
      key = key.to_sym

      case key
      when :ticket
        evaluate_on
      when :requester
        evaluate_on.requester
      else
        evaluate_on
      end
    end
  end
end
