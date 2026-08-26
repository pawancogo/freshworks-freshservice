# frozen_string_literal: true
module Karafka
  module Csat
    module SurveySandboxServiceHelper
      private

      def update_instance_configuration
        return if model['survey']&.dig('is_template') # for template crud scenario
        survey = ::Dynamic::Csat::Survey.new(id: model['survey_id'], config: model['survey'] || survey_config)
        survey.populate_configuration

        return unless model['prev_survey_data'] && !model['prev_survey_data']['workspace_id'].eql?(model['survey']['workspace_id'])
        old_survey = ::Dynamic::Csat::Survey.new(id: model['survey_id'], config: model['prev_survey_data'])
        old_survey.remove_configuration
      end

      def remove_instance_configuration
        survey = ::Dynamic::Csat::Survey.new(id: model['survey_id'], config: model['survey'] || survey_config)
        survey.remove_configuration
      end
    end
  end
end
