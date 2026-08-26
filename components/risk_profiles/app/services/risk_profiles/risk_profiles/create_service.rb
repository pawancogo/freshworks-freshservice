# frozen_string_literal: true

module RiskProfiles
  module RiskProfiles
    class CreateService
      attr_reader :workspace, :delegator

      def initialize(workspace:, delegator:)
        @workspace = workspace
        @delegator = delegator
      end

      def call
        @risk_profile = workspace.change_risk_profiles.build(delegator.permitted_params)
        delegator.item = @risk_profile
        return failure_response(delegator.errors) unless delegator.valid?
        if @risk_profile.save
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
