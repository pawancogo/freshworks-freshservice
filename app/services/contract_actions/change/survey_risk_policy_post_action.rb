# frozen_string_literal: true

module ContractActions
  module Change
    class SurveyRiskPolicyPostAction
      def call(item:, context:, action:)
        return unless item.is_a?(::Policy::Change::RiskPolicy)
        return if item.respond_to?(:draft?) && item.draft?

        current_survey_id = (action == :destroy) ? nil : item.survey_id
        previous_survey_id = context[:previous_survey_id]

        return if current_survey_id.blank? && previous_survey_id.blank?

        contract = context[:contract]
        workspace = context[:workspace]

        if current_survey_id.present?
          policy_ids = find_policy_ids(contract, workspace, current_survey_id)
          ::Change::SurveyRiskPolicyService.new(current_survey_id).update_risk_settings(policy_ids)
        end

        return unless previous_survey_id.present? && previous_survey_id != current_survey_id

        policy_ids = find_policy_ids(contract, workspace, previous_survey_id)
        ::Change::SurveyRiskPolicyService.new(previous_survey_id).update_risk_settings(policy_ids)
      end

      private

      def find_policy_ids(contract, workspace, survey_id)
        scope = contract.scoper(workspace).not_deleted.standalone.includes(:policy_detail)
        contract.apply_filters(scope, { survey_id: survey_id.to_s }).map(&:id).map(&:to_s)
      end
    end
  end
end
