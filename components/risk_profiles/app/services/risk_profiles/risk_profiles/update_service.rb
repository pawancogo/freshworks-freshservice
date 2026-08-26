# frozen_string_literal: true

module RiskProfiles
  module RiskProfiles
    class UpdateService
      attr_reader :risk_profile, :delegator

      def initialize(risk_profile:, delegator:)
        @risk_profile = risk_profile
        @delegator = delegator
        @delegator.item = risk_profile
      end

      def call
        return failure_response(delegator.errors) unless delegator.valid?

        if @risk_profile.update(delegator.permitted_params)
          success_response
        else
          failure_response(@risk_profile.errors)
        end
      end

      private

      def success_response
        { success: true, risk_profile: @risk_profile }
      end

      def failure_response(errors)
        { success: false, errors: errors }
      end
    end
  end
end
