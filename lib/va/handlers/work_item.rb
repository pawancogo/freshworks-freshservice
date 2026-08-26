# frozen_string_literal: true
module Va
  module Handlers
    class WorkItem < RuleEngine::Handlers::RuleHandler
      def matches(evaluate_on)
        result = DevopsPlatform::Assertion::WorkItemService.new(@rule_hash, evaluate_on).call
        result[Va::Constants::KEY_PRESENT]
      end
    end
  end
end
