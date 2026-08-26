# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::SurveysController do
  include TicketHelper
  include APIAuthHelper
  include SurveysHelper

  setup :activate_authlogic

  before_all do
    @csat_v4 = true if @csat_v4
  end
  
  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end  

  # PUT : Ticket Customer Satisfaction
  describe 'PUT #rating' do

    before(:each) do
      @account.surveys.destroy_all
    end

    context 'When user not logged in' do
      it 'returns unauthorized' do
        put :rating, params: { id: "not_existing_#{Random.rand(1000)}" }, format: :json
        expect(response).to have_http_status(:unauthorized)
        result = parse_json(response)
        expect(result['error']).to eq('You must be logged in to perform this action')
      end
    end

    context 'When user is logged in :' do
      let(:ticket) { create_ticket }
      before(:each) do
        @user = create_dummy_customer
        log_in(ticket.requester)
      end

      context 'submits with invalid ticket' do
        it 'responds with record_not_found' do
          put :rating, params: { id: "not_existing_#{Random.rand(100000)}" }, format: :json
          expect(response).to have_http_status(:not_found)
          result = parse_json(response)
          expect(result['error']).to eq('Record Not Found')
        end
      end

      context 'submits survey of other department ticket' do
        it 'responds with forbidden' do
          @dept_user = add_new_user(@account)
          dept_ticket = create_ticket({requester_id: @dept_user.id})
          survey = create_dummy_survey # active survey
          rating = survey.options.first[:code]
          put :rating, params: { id: dept_ticket.display_id, rating: rating }, format: :json
          expect(response).to have_http_status(:forbidden)
          result = parse_json(response)
          expect(result['error']).to eq('You do not have access to perform this action')
        end
      end

      context 'submits with valid ticket and valid rating' do
        it 'responds success' do
          feedback = Faker::Lorem.sentence
          survey = create_dummy_survey # active survey
          rating = survey.options.first[:code]
          put :rating, params: { id: ticket.display_id, rating: rating, feedback: feedback }, format: :json
          expect(response).to have_http_status(:ok)
          expect(ticket.notes.last.body).to eq(feedback)
        end
      end
    end
  end

  context 'migrated survey cases' do
    before(:each) do
      @user = create_dummy_customer
      log_in(@user)
      @survey = create_migrated_survey
      @primary_question = @survey.survey_questions[0]
      @followup_question = @survey.survey_questions[1]
      @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })
    end
    it 'should be able to fill survey' do
      put :rating, params: { id: @ticket.display_id, survey_id: @survey.id, questionnaire_data: { @primary_question&.id.to_s => @primary_question.survey_question_choices[0]&.id, @followup_question&.id => 'Very Bad' }}, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'should udpate score for unhappy rating' do
      put :rating, params: { id: @ticket.display_id, survey_id: @survey.id, questionnaire_data: { @primary_question&.id.to_s => @primary_question.survey_question_choices[0]&.id, @followup_question&.id => 'Very Bad' }}, format: :json
      expect(response).to have_http_status(:ok)
      @ticket.support_scores.last.score.should be_eql(-10)
    end

    it 'should udpate score for happy rating' do
      put :rating, params: { id: @ticket.display_id, survey_id: @survey.id, questionnaire_data: { @primary_question&.id.to_s => @primary_question.survey_question_choices[2]&.id, @followup_question&.id => 'Very Bad' }}, format: :json
      expect(response).to have_http_status(:ok)
      @ticket.support_scores.last.score.should be_eql(10)
    end
  end

  context 'Newgen survey cases' do

    before(:each) do
      @user = create_dummy_customer
      log_in(@user)
      @survey = create_v4_survey
      @survey_question = create_survey_question({survey_id: @survey.id, question_properties: 4})
      @survey_question_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 1, rating: 20})
      @survey_question_choice_second = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 2, rating: 10})
      @survey_question_choice_third = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 3, rating: 0})
      @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })
    end

    it 'should create survey result' do
      put :rating, params: { id: @ticket.display_id, survey_id: @survey.id, questionnaire_data: { @survey_question&.id.to_s => @survey_question_choice_first&.id }}, format: :json
      @survey.survey_results.count.should be_eql(1)
    end

    it 'should udpate score for unhappy rating' do
      put :rating, params: { id: @ticket.display_id, survey_id: @survey.id, questionnaire_data: { @survey_question&.id.to_s => @survey_question_choice_third&.id }}, format: :json
      @ticket.support_scores&.last&.score&.should be_eql(-10)
    end

    it 'should udpate score for happy rating' do
      put :rating, params: { id: @ticket.display_id, survey_id: @survey.id, questionnaire_data: { @survey_question&.id.to_s => @survey_question_choice_first&.id }}, format: :json
      @ticket.support_scores.last.score.should be_eql(10)
    end

    it 'should create survey result for multiselect options' do
      @survey_question_new = create_survey_question({survey_id: @survey.id, question_type: 2})
      @survey_question2_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_new.id, position: 1, rating: 20})
      @survey_question2_choice_second = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_new.id, position: 2, rating: 10})
      @survey_question2_choice_third = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_new.id, position: 3, rating: 0})
      data = { @survey_question_new&.id.to_s => [ @survey_question2_choice_first&.id, @survey_question2_choice_second&.id ]}
      put :rating, params: { id: @ticket.display_id, survey_id: @survey.id, questionnaire_data: data }, format: :json
      @survey.survey_results.count.should be_eql(1)
    end
  end
end
