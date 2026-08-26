# frozen_string_literal: true

module RiskProfiles
  module RiskProfiles
    class DestroyService
      attr_reader :risk_profile, :delegator

      def initialize(risk_profile:, delegator:)
        @risk_profile = risk_profile
        @delegator = delegator
        @delegator.item = risk_profile
      end

      def call
        return failure_response(delegator.errors) unless delegator.valid?

        if @risk_profile.destroy
          {
            success: true
          }
        else
          failure_response(@risk_profile.errors)
        end
      end

      def failure_response(errors)
        { success: false, errors: errors }
      end
    end
  end
end
