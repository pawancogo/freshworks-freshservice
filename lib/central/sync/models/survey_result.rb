# frozen_string_literal: true
module Central::Sync::Models
  class SurveyResult < Base
    attr_reader :survey_id, :surveyable_id, :surveyable_type

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'survey_results',
        updated_at: 'survey_results'
      },
      equals: {
        survey_id: 'survey_results',
        surveyable_id: 'survey_results',
        surveyable_type: 'survey_results'
      },
      in: {
        id: 'survey_results'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @survey_id = args[:survey_id]
      @surveyable_id, @surveyable_type = parse_surveyable_id_and_type(args)
    end

    private

    def association
      :survey_results
    end

    def parse_surveyable_id_and_type(args)
      [args[:ticket_id], 'Helpdesk::Ticket'] if args[:ticket_id].present?
    end
  end
end
