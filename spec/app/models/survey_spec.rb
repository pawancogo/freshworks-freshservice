# frozen_string_literal: true
require 'rails_helper'
RSpec.describe SurveyQuestion, type: :model do
  include WorkspacesHelper

  describe 'workspace survey seed' do
    it 'should seed a survey for new workspace created with survey name having ws name' do
      ws_name = Faker::Name.name
      new_ws = create_workspace(name: ws_name, template_type: :it)
      SeedFu::PopulateSeed.populate(['db/itil/fixtures/workspaces'], ['10975w_survey.rb'])
      survey = new_ws.surveys.first
      expect(survey.name).to eq("Default Survey (#{ws_name})")
      survey_question = survey.survey_questions.first
      expect(survey.created_at <= survey_question.created_at).to(be_truthy)
    end

    it 'should return false for migrated_survey' do
      ws_name = Faker::Name.name
      new_ws = create_workspace(name: ws_name, template_type: :it)
      SeedFu::PopulateSeed.populate(['db/itil/fixtures/workspaces'], ['10975w_survey.rb'])
      survey = new_ws.surveys.first
      expect(survey.old_survey_version?).to be_falsey
    end
  end
end
