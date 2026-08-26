# frozen_string_literal: true
module Central::Sync::Models
  class Survey < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'surveys',
        updated_at: 'surveys'
      },
      in: {
        id: 'surveys'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :surveys
    end

    def push_to_central_v2(survey)
      super
      survey_questions = survey.survey_questions.includes(:survey_question_choices)
      survey_question_options = construct_central_options('survey_question')
      survey_question_choices_options = construct_central_options('survey_question_choices')
      survey_questions.each do |question|
        question.send(:push_to_central_v2, question.collect_properties_v2(survey_question_options))
        question.survey_question_choices.each do |choice|
          choice.send(:push_to_central_v2, choice.collect_properties_v2(survey_question_choices_options))
        end
      end
    end
  end
end
