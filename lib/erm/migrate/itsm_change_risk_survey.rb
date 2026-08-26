# frozen_string_literal: true
module Erm
  module Migrate
    class ItsmChangeRiskSurvey
      def self.post_execute!(_args = {})
        Rails.logger.info("Initiating Onboarding to Survey Risk Module #{Account.current.id}")
        response = ::Csat::TenantService.call(action: :onboard_risk_module)
        response[:success]
      rescue StandardError => e
        Rails.logger.error "ITSM Change Risk Survey Onboarding failed #{Account.current.id} with #{e.message}"
        false
      end
    end
  end
end
