# frozen_string_literal: true

module Change
  class SurveyRiskPolicyService
    def initialize(survey_id)
      @survey_id = survey_id
    end

    def update_risk_settings(policy_ids)
      return false if @survey_id.blank?

      response = RiskSurveyService.call(
        action: :update_risk_settings,
        params: {
          survey_id: @survey_id,
          risk_settings: { associated_policy_ids: Array(policy_ids) }
        }
      )
      handle_response(response)
    rescue StandardError => e
      Rails.logger.error("Failed to update survey risk settings: #{e.message}")
      false
    end

    private

    def handle_response(response)
      if response[:success] != false
        Rails.logger.info("Successfully updated survey #{@survey_id} risk settings")
        true
      else
        Rails.logger.error("Failed to update survey #{@survey_id} risk settings")
        false
      end
    end
  end
end
