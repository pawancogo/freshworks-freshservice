# frozen_string_literal: true
module Ticket
  class SurveyResultTransformer < Blueprinter::Transformer
    def transform(result_hash, object, options = {})
      return unless object.feedback? && options[:select_fields].include?(:feedback)
      survey_result = object.survey_result
      return unless survey_result
      view = survey_result.ss_response_id.present? ? :ticket_survey_score : :note_show
      result_hash[:survey_result] = SurveyResultBlueprint.render_as_hash(object.survey_result, view: view)
    end
  end
end
