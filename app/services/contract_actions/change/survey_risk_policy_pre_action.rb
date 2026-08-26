# frozen_string_literal: true

module ContractActions
  module Change
    class SurveyRiskPolicyPreAction
      def call(item:, context:)
        context[:previous_survey_id] = item&.respond_to?(:survey_id) ? item.survey_id : nil
      end
    end
  end
end
