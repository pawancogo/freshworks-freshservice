# frozen_string_literal: true

require 'spec_helper'

describe SurveyResultBlueprint do
  include TicketHelper
  include GroupHelper
  include SurveysHelper
  include CentralMethodsHelper

  let(:ticket) { create_ticket }

  before { @agent.make_current }
  describe 'SurveyResultBlueprint' do

    before_all do
      @group = create_group(@account, {name: 'survey'})
      @user = create_dummy_customer
      @user.make_current
      @survey = create_migrated_survey
      @survey_result = create_survey_result({user_id: @user.id, survey_id: @survey.id})
    end

    it 'should render note_show fields' do
      expected_keys = %w(id score feedback_text rating)
      json = SurveyResultBlueprint.render_as_json(@survey_result, view: :note_show)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render questionnaire_data fields' do
      expected_keys = %w(text feedback_qn feedback question_data)
      json = SurveyResultBlueprint.render_as_json(@survey_result, view: :questionnaire_data)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render questionnaire_data fields - when response_data is  present' do
      expected_keys = %w(text feedback_qn feedback question_data)

      survey = create_migrated_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})
      text_question = create_survey_question({survey_id: @survey.id, question_type: 3})

      survey_result = create_survey_result({user_id: @user.id, survey_id: survey.id})
      survey_result.rating = 301
      survey_result.response_data = { choice_question&.id.to_s => choice_question&.survey_question_choices[0]&.id, text_question&.id.to_s => 'Good' }

      json = SurveyResultBlueprint.render_as_json(survey_result, view: :questionnaire_data)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render questionnaire_data fields - when note is present' do
      expected_keys = %w(text feedback_qn feedback question_data)

      survey = create_migrated_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})
      text_question = create_survey_question({survey_id: @survey.id, question_type: 3})

      survey_result = create_survey_result({user_id: @user.id, survey_id: survey.id})
      survey_result.rating = 301
      survey_result.response_data = { choice_question&.id.to_s => choice_question&.survey_question_choices[0]&.id, text_question&.id.to_s => 'Good' }

      ticket = create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])

      note = Helpdesk::Note.new()
      note.user_id = @user.id
      note.notable_id = ticket.id
      note.notable_type = 'Helpdesk::Ticket'
      note.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['feedback']
      note.account_id = @account.id
      note.private = false
      note.save!
      survey_result.remark_note = note
      survey_result.save!

      json = SurveyResultBlueprint.render_as_json(survey_result, view: :questionnaire_data)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render support_show fields' do
      expected_keys = %w(text feedback_qn feedback question_data code responded_on question thanks_message response_data)
      json = SurveyResultBlueprint.render_as_json(@survey_result, view: :support_show)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render support_show fields - when current user is not set' do
      user = User.current
      User.reset_current
      expected_keys = %w(text feedback_qn feedback question_data code responded_on question thanks_message response_data)
      json = SurveyResultBlueprint.render_as_json(@survey_result, view: :support_show)
      (json.keys & expected_keys).should be_eql(expected_keys)
      ensure
        user.make_current
    end

    it 'should render support_show fields - when response_data is  present' do
      expected_keys = %w(text feedback_qn feedback question_data code responded_on question thanks_message response_data)

      survey = create_migrated_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})
      text_question = create_survey_question({survey_id: @survey.id, question_type: 3})

      survey_result = create_survey_result({user_id: @user.id, survey_id: survey.id})
      survey_result.rating = 301
      survey_result.response_data = { choice_question&.id.to_s => choice_question&.survey_question_choices[0]&.id, text_question&.id.to_s => 'Good' }
      survey_result.updated_at = nil
      survey_result.save!
      json = SurveyResultBlueprint.render_as_json(survey_result, view: :support_show)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render support_show fields - when note is present' do
      expected_keys = %w(text feedback_qn feedback question_data code responded_on question thanks_message response_data)

      survey = create_migrated_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})
      text_question = create_survey_question({survey_id: @survey.id, question_type: 3})

      survey_result = create_survey_result({user_id: @user.id, survey_id: survey.id})
      survey_result.rating = 301
      survey_result.response_data = { choice_question&.id.to_s => choice_question&.survey_question_choices[0]&.id, text_question&.id.to_s => 'Good' }

      ticket = create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])

      note = Helpdesk::Note.new()
      note.user_id = @user.id
      note.notable_id = ticket.id
      note.notable_type = 'Helpdesk::Ticket'
      note.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['feedback']
      note.account_id = @account.id
      note.private = false
      note.save!
      survey_result.remark_note = note
      survey_result.save!

      json = SurveyResultBlueprint.render_as_json(survey_result, view: :support_show)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render response_data fields' do
      expected_keys = %w(feedback_qn feedback question_data feedback_text updated_at rating response_data survey)
      json = SurveyResultBlueprint.render_as_json(@survey_result, view: :response_data)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render public_api_survey fields' do
      survey = create_dummy_survey
      survey_result = create_survey_result({user_id: @user.id, survey_id: survey.id})
      expected_keys = %w(id created_at overall_rating_text overall_rating primary_question questionnaire_responses)
      survey_result.rating = 101
      json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render public_api_survey fields - when response_data is  present' do
      expected_keys = %w(id created_at overall_rating_text overall_rating primary_question questionnaire_responses)

      survey = create_dummy_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})
      text_question = create_survey_question({survey_id: survey.id, question_type: 3})

      survey_result = create_survey_result({user_id: @user.id, survey_id: survey.id})
      survey_result.rating = 301
      survey_result.response_data = { choice_question&.id.to_s => choice_question&.survey_question_choices[0]&.id, text_question&.id.to_s => 'Good' }

      json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      choice_question&.destroy
      text_question&.destroy
      survey_result.destroy
      survey&.destroy
    end

    it 'should render public_api_survey_v4 fields' do
      expected_keys = %w(id created_at overall_rating_text overall_rating primary_question score questionnaire_responses)
      json = SurveyResultBlueprint.render_as_json(@survey_result, view: :public_api_survey_v4)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render public_api_survey_v4 fields - when survey response choice matches rating' do
      expected_keys = %w(id created_at overall_rating_text overall_rating primary_question score questionnaire_responses)

      survey = create_dummy_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})
      text_question = create_survey_question({survey_id: survey.id, question_type: 3})

      survey.config[:followup_map] = {301 => choice_question&.id, 201 => text_question&.id}
      survey.save!

      survey_result = create_survey_result({user_id: @user.id, survey_id: survey.id})
      survey_result.rating = 301
      survey_result.response_data = { choice_question&.id.to_s => choice_question&.survey_question_choices[0]&.id, text_question&.id.to_s => 'Good' }

      json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey_v4)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      choice_question&.destroy
      text_question&.destroy
      survey_result.destroy
      survey&.destroy
    end

    it 'should render public_api_survey_v4 fields - when survey response choice does not match rating' do
      expected_keys = %w(id created_at overall_rating_text overall_rating primary_question score questionnaire_responses)

      survey = create_dummy_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})
      text_question = create_survey_question({survey_id: survey.id, question_type: 3})

      survey.config[:followup_map] = {301 => choice_question&.id, 201 => text_question&.id}
      survey.save!

      survey_result = create_survey_result({user_id: @user.id, survey_id: survey.id})
      survey_result.rating = 101
      survey_result.response_data = { choice_question&.id.to_s => choice_question&.survey_question_choices[0]&.id, text_question&.id.to_s => 'Good' }

      json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey_v4)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      choice_question&.destroy
      text_question&.destroy
      survey_result.destroy
      survey&.destroy
    end

    it 'should render public_api_survey_v4 fields - when survey result does not belong to old_survey_version' do
      expected_keys = %w(id created_at overall_rating_text overall_rating primary_question score questionnaire_responses)

      survey = create_dummy_survey
      survey.config[:followup_map] = {301 => 301, 201 => 201}
      survey.save!

      survey_result = create_survey_result({user_id: @user.id, survey_id: survey.id})
      survey_result.rating = 301

      json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey_v4)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey_result.destroy
      survey&.destroy
    end
    # Cannot cover the following cases as it results in NoMethodError while covering ( should render public_api_survey_v4 fields - when survey questions is empty , should render support_show fields - when current acc & user is not set )

    context 'csat_survey - public api response' do
      it 'should render public_api_survey_v4 response' do
        survey_result = create_csat_survey_result(ticket)
        survey_result.response_data = survey_result.response_data.merge({ score_data: { acquired_score: 10, total_score: 15 }})
        survey_result.save(validate: false)
        detailed_data = [{ 'score' => { 'max_score' => 4, 'given_score' => 1 }, 'name' => 'Q_ipdo0', 'question' => 'choice 1', 'answer' => 'Choice 1', 'question_id' => '2a7098e7-decb-4b94-ade2-396a5ccf918b' }, { 'name' => 'Q_ipdo0', 'question' => 'choice 1', 'answer' => nil, 'question_id' => '2a7098e7-decb-4b94-ade2-396a5ccf918asd' }]
        expected_result = [
          {
            'question' => {
              'question_text' => 'choice 1'
            },
            'answers' => [
              {
                'answer_text' => 'Choice 1'
              }
            ]
          }
        ]
        allow_any_instance_of(::Csat::Proxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: { 'detailed_data' => detailed_data}))
        json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey_v4)
        expect(json['questionnaire_responses']).to eq(expected_result)
      end

      it 'should render public_api_survey_v4 response - when current user is not set' do
        survey_result = create_csat_survey_result(ticket)
        survey_result.response_data = survey_result.response_data.merge({ score_data: { acquired_score: 10, total_score: 15 }})
        survey_result.save(validate: false)
        detailed_data = [{ 'score' => { 'max_score' => 4, 'given_score' => 1 }, 'name' => 'Q_ipdo0', 'question' => 'choice 1', 'answer' => 'Choice 1', 'question_id' => '2a7098e7-decb-4b94-ade2-396a5ccf918b' }]
        expected_result = detailed_data.map do |question_data|
          {
            'question' => {
              'question_text' => question_data['question']
            },
            'answers' => [
              {
                'answer_text' => question_data['answer'].to_s
              }
            ]
          }
        end
        allow(User).to receive(:current).and_return(nil)
        allow(::Csat::SurveyService).to receive(:call).and_return({ 'detailed_data' => detailed_data})
        json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey_v4)
        expect(json['questionnaire_responses']).to eq(expected_result)
      end

      it 'should render public_api_survey_v4 response - with all type of question' do
        survey_result = create_csat_survey_result(ticket)
        survey_result.response_data = survey_result.response_data.merge({ score_data: { acquired_score: 10, total_score: 15 }})
        survey_result.save(validate: false)
        allow(User).to receive(:current).and_return(nil)
        allow(::Csat::SurveyService).to receive(:call).and_return({ 'detailed_data' => ss_survey_response_with_all_type_of_questions })
        json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey_v4)
        expect(json['questionnaire_responses']).to be_present
      end

      it 'should render public_api_survey_v4 response - with question is not answered' do
        survey_result = create_csat_survey_result(ticket)
        survey_result.response_data = survey_result.response_data.merge({ score_data: { acquired_score: 10, total_score: 15 }})
        survey_result.save(validate: false)
        allow(User).to receive(:current).and_return(nil)
        allow(::Csat::SurveyService).to receive(:call).and_return({ 'detailed_data' => [{ 'question' => 'Single choice question', 'answer' => nil }, { 'question' => 'Single choice question1' } ] })
        json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey_v4)
        expect(json['questionnaire_responses']).to eq([])
      end

      it 'should not render public_api_survey_v4 question response - when survey service response call failure' do
        survey_result = create_csat_survey_result(ticket)
        survey_result.response_data = survey_result.response_data.merge({ score_data: { acquired_score: 10, total_score: 15 }})
        survey_result.save(validate: false)
        allow(User).to receive(:current).and_return(ticket.requester)
        allow_any_instance_of(::Csat::Proxy).to receive(:call).and_return(Faraday::Response.new(status: 400, body: nil ))
        json = SurveyResultBlueprint.render_as_json(survey_result, view: :public_api_survey_v4)
        expect(json['questionnaire_responses']).to eq([])
      end
    end
  end
end
