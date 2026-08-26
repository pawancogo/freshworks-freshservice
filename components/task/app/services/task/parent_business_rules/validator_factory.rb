# frozen_string_literal: true

module Task
  module ParentBusinessRules
    class ValidatorFactory
      def self.build(parent:, action_name:, params:, controller:)
        validator_class = case parent
                          when Helpdesk::Ticket, Itil::Change
                            ItilBusinessRulesV1Validator
                          when Itil::Problem
                            ItilBusinessRulesV2Validator
        end

        return nil unless validator_class

        validator_class.new(
          parent: parent,
          action_name: action_name,
          params: params,
          controller: controller
        )
      end
    end
  end
end
