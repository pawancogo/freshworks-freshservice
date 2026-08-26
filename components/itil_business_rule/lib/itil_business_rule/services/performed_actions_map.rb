# frozen_string_literal: true

module ItilBusinessRule
  module Services
    # PerformedActionsMap will maintain the history of reversal fields scoped at an item level if item_id exists in the rule.
    # This is because multiple items can have fields with same name.
    class PerformedActionsMap
      delegate :key?, to: :scope

      def initialize
        @map = {}
      end

      def value(property)
        scope.dig(property)
      end

      def add(property, new_value)
        current_value = value(property) || []
        scope[property] = current_value.concat(new_value).tap(&:uniq!)
      end

      private

      def scope
        @map
      end
    end
  end
end
