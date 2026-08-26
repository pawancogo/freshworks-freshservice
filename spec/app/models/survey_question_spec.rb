# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SurveyQuestion, type: :model do
  def create_choice(survey_question, attributes = {})
    SurveyQuestionChoice.create({ survey_question_id: survey_question.id }.merge(attributes))
  end

  let(:survey) { Survey.create }
  let(:survey_question) { SurveyQuestion.create(survey: survey) }

  describe 'associations' do
    it 'marks all associated choices as deleted' do
      choice1 = create_choice(survey_question, {})
      choice2 = create_choice(survey_question, {})
      choice3 = create_choice(survey_question, { deleted: true })

      allow(survey_question).to receive(:survey_question_choices).and_return([choice1, choice2, choice3])
      survey_question.delete_choices

      expect(choice1).to be_deleted
      expect(choice2).to be_deleted
      expect(choice3).to be_deleted
    end

    describe 'associations and ordering' do
      it 'should order survey_question_choices by position' do
        choice1 = create_choice(survey_question, rating: 1, position: 1)
        choice2 = create_choice(survey_question, rating: 2, position: 3)
        choice3 = create_choice(survey_question, rating: 3, position: 2)

        expect(survey_question.survey_question_choices.order(:position)).to eq([choice1, choice3, choice2])
      end

      it 'does not include deleted choices' do
        create_choice(survey_question, position: 1, rating: 3, deleted: true)
        choice2 = create_choice(survey_question, position: 2, rating: 3, deleted: false)

        expect(survey_question.survey_question_choices).to eq([choice2])
      end

      it 'sets up inverse association' do
        choice = create_choice(survey_question)
        expect(choice.survey_question).to eq(survey_question)
      end

      it 'maintains the inverse association without additional database queries' do
        survey = Survey.create
        survey_question = SurveyQuestion.create(survey: survey)
        SurveyQuestionChoice.create(survey_question: survey_question)
        expect(survey_question.object_id).to eq(survey_question.survey_question_choices.first.survey_question.object_id)
      end
    end
  end
end
