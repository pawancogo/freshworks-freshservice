require 'spec_helper'

RSpec.describe Support::SurveysController do
  include TicketHelper
  include GroupHelper
  include SurveysHelper
  include CentralMethodsHelper

  setup :activate_authlogic

  before_all do
    @group = create_group(@account, {:name => "survey"})
    @user = create_dummy_customer
  end

  before(:each) do
    log_in(@user)
    @survey = create_dummy_survey
  end

  it "should not allow to rate a surveyed link" do
    ticket = create_ticket({ :status => 2 }, @group)
    body = "New note"
    note = ticket.notes.build({:note_body_attributes => {:body => Faker::Lorem.sentence,:body_html => "<p>#{body}</p>"},
             :user_id => @user.id, :source => 2})
    note.save_note
    send_while = rand(1..4)
    s_handle = create_survey_handle(ticket, send_while, note)
    s_handle.rated = true
    s_handle.save
    rating_type = rand(1..3)

    get :new, params: { :survey_code => s_handle.id_token, :rating => Survey::CUSTOMER_RATINGS[rating_type] }
    SurveyHandle.find(s_handle.id).survey_result.should be_nil
  end

  it "should send error if survey token is invalid" do
    get :new, params: { :survey_code => Faker::Lorem.characters(number: 8), :rating => 101 }
    expect(response).to redirect_to "/"
  end

  it "should allow preview link" do
    survey = Survey.active
    survey_result = SurveyResult.new
    jwt_token = survey_result.generate_survey_token(true,survey.config)
    get :new, params: { :survey_code => jwt_token, :rating => 101 }
    expect(response).to be_successful
  end

  it "should update the survey result for new csat" do
    survey = Survey.active
    survey_result = survey.survey_results.new
    survey_result.save
    jwt_token = survey_result.generate_survey_token(true,survey.config)
    post :create, params: { :survey_code => jwt_token, :rating => 101 }
    response.should render_template "support/surveys/_csat_rating"
  end

  it "should create the survey result for old csat" do
    ticket = create_ticket({ :status => 3 }, @group)
    survey = ticket.account.survey
    s_handle = survey.survey_handles.create_handle_for_notification(ticket,8)
    survey_result_count = survey.survey_results.count
    post :create, params: { survey_code: s_handle.id_token, rating: 1, survey: {} }, format: :html, as: :json
    survey.survey_results.count.should be_eql(survey_result_count+1)
    response.should render_template "support/surveys/_index"
  end

  it "should update the survey result from portal" do
    survey = Survey.active
    ticket = create_ticket({ :status => 2, :requester_id => User.current.id }, @group)
    put :create_for_portal, params: { feedback: Faker::Lorem.sentence, ticket_id: ticket.display_id, survey_id: survey.id }
    survey.survey_results.last.remark_note_id.should be_eql(ticket.notes.last.id)
  end

  it "should not allow to rate from portal for unauthorized user" do
    survey = Survey.active
    ticket = create_ticket({ :status => 2}, @group)
    put :create_for_portal, params: { :rating => 101, 
                            :feedback => Faker::Lorem.sentence, 
                            :ticket_id => ticket.display_id }
    survey.survey_results.count.should be_eql(0)
  end

  it "should not update the survey result from portal for invalid rating" do
    survey = Survey.active
    ticket = create_ticket({ :status => 2}, @group)
    put :create_for_portal, params: { :rating => 111, 
                            :feedback => Faker::Lorem.sentence, 
                            :ticket_id => ticket.display_id }
    survey.survey_results.count.should be_eql(0)
  end

  it "should render thanks page for change in config of survey already and sent" do
    survey = Survey.active
    survey_result = survey.survey_results.new
    survey_result.save
    jwt_token = survey_result.generate_survey_token(true,survey.config)
    update_survey_config survey
    get :new, params: { :survey_code => jwt_token, :rating => 201 }
    response.should render_template "support/surveys/_csat_rating"
  end

  it "should render index page for old csat config changed" do
    ticket = create_ticket({ :status => 3 }, @group)
    survey = ticket.account.survey
    s_handle = survey.survey_handles.create_handle_for_notification(ticket,8)
    update_survey_config survey
    get :new, params: { :survey_code => s_handle.id_token, :rating => 1 }
    response.should render_template "support/surveys/_index"
  end

  context 'Newgen survey cases' do

    before(:each) do
      @survey = create_v4_survey
      @survey_question = create_survey_question({survey_id: @survey.id, question_properties: 4})
      @survey_question_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 1, rating: 20})
      @survey_question_choice_second = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 2, rating: 10})
      @survey_question_choice_third = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 3, rating: 0})
      @survey_question_two = create_survey_question({survey_id: @survey.id, question_type: 2})
      @survey_question2_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_two.id, position: 1, rating: 20})
      @survey_question2_choice_second = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_two.id, position: 2, rating: 10})
      @survey_question2_choice_third = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_two.id, position: 3, rating: 0})
      @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })
    end

    it "should create survey result" do
      put :create_for_portal, params: { questionnaire_data: { @survey_question&.id.to_s => @survey_question_choice_first&.id },
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      @survey.survey_results.count.should be_eql(1)
    end

    it "should udpate score for unhappy rating" do
      put :create_for_portal, params: { questionnaire_data: { @survey_question&.id.to_s => @survey_question_choice_third&.id },
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      @ticket.support_scores&.last&.score&.should be_eql(-10)
    end

    it "should udpate score for happy rating" do
      put :create_for_portal, params: { questionnaire_data: { @survey_question&.id.to_s => @survey_question_choice_first&.id },
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      @ticket.support_scores.last.score.should be_eql(10)
    end

    it "should create survey result for multiselect options " do
      data = { @survey_question_two&.id.to_s => [ @survey_question2_choice_first&.id, @survey_question2_choice_second&.id ]}
      put :create_for_portal, params: { questionnaire_data: data,
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      @survey.survey_results.count.should be_eql(1)
    end
  end

 context 'Newgen surveys without score ' do
    before(:each) do
      @survey = create_v4_survey
      @survey_question = create_survey_question({survey_id: @survey.id})
      @survey_question_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 1 })
      @survey_question_choice_second = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 2 })
      @survey_question_choice_third = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 3 })
      @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })
    end

    it 'should create survey result' do
      @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })
      put :create_for_portal, params: { questionnaire_data: { @survey_question&.id.to_s => @survey_question_choice_first&.id },
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      @survey.survey_results.count.should be_eql(1)
    end

    it 'should not udpate score' do
      @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })
      put :create_for_portal, params: { questionnaire_data: { @survey_question&.id.to_s => @survey_question_choice_third&.id },
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      @ticket.support_scores.should be_empty
    end

  end

  context 'Migrated survey cases' do
    before(:each) do
      @survey = create_migrated_survey
      @primary_question = @survey.survey_questions[0]
      @followup_question = @survey.survey_questions[1]
      @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })
    end

    it 'should update survey result for migrated survey' do
      put :create_for_portal, params: { questionnaire_data: { @primary_question&.id.to_s => @primary_question.survey_question_choices[0]&.id, @followup_question&.id => "Very Bad" },
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      @survey.survey_results.count.should be_eql(1)
    end

    it 'should udpate score for unhappy rating' do
      put :create_for_portal, params: { questionnaire_data: { @primary_question&.id.to_s => @primary_question.survey_question_choices[0]&.id, @followup_question&.id => "Very Bad" },
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      @ticket.support_scores.last.score.should be_eql(-10)
    end

    it 'should udpate score for happy rating' do
      put :create_for_portal, params: { questionnaire_data: { @primary_question&.id.to_s => @primary_question.survey_question_choices[2]&.id },
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      @ticket.support_scores.last.score.should be_eql(10)
    end

    it 'should add folloup question response in notes' do
      followup_text = Faker::Lorem.sentence
      put :create_for_portal, params: { questionnaire_data: { @primary_question&.id.to_s => @primary_question.survey_question_choices[0]&.id, @followup_question&.id.to_s => followup_text},
                              ticket_id: @ticket.display_id,
                              survey_id: @survey.id }
      sresult = @survey.survey_results.last
      sresult.remark_note.should be_present
      sresult.remark_note&.note_lite_body&.body.should be_eql(followup_text)
    end

  end

  context 'central_properties' do
    it 'for survey create' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        survey = create_dummy_survey
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Survey' }.first[:args][0][:params]
        v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
        v2_response = v2_obj.safe_send(:build_payload, v2_params)
        expect(JsonCompare.get_diff(JSON.parse(v2_response[:payload][:changes][:model_changes].to_json), JSON.parse(survey_create_model_changes(survey).to_json))).to eq({})
        expect(JsonCompare.get_diff(JSON.parse(v2_response[:payload][:model_properties].to_json), JSON.parse(survey_create_model_properties(survey).to_json))).to eq({})
      end
    end
    it 'for survey update' do
      survey = create_dummy_survey
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        survey.update(send_while: 4)
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Survey' }.first[:args][0][:params]
        v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
        v2_response = v2_obj.safe_send(:build_payload, v2_params)
        expect(JsonCompare.get_diff(JSON.parse(v2_response[:payload][:changes][:model_changes].to_json), JSON.parse(survey_create_model_changes(survey).to_json))).to eq({})
        expect(JsonCompare.get_diff(JSON.parse(v2_response[:payload][:model_properties].to_json), JSON.parse(survey_create_model_properties(survey).to_json))).to eq({})
      end
    end

    it 'for survey destroy' do
      survey = create_dummy_survey
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        survey.destroy
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Survey' }.first[:args][0][:params]
        v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
        v2_response = v2_obj.safe_send(:build_payload, v2_params)
        expect(JsonCompare.get_diff(JSON.parse(v2_response[:payload][:changes][:model_changes].to_json), JSON.parse(survey_create_model_changes(survey).to_json))).to eq({})
      end
    end

    # it 'for survey question create' do
    #   Sidekiq::Worker.clear_all
    #   Sidekiq::Testing.fake! do
    #     survey = create_dummy_survey
    #     v2_params.each { |x| x.deep_symbolize_keys! }
    #     v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyQuestion' }.first[:args][0][:params]
    #     v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    #     v2_response = v2_obj.safe_send(:build_payload, v2_params)
    #     expect(JsonCompare.get_diff(JSON.parse(v2_response[:payload][:changes][:model_changes].to_json), JSON.parse(survey_question_model_changes(question).to_json))).to eq({})
    #     expect(JsonCompare.get_diff(JSON.parse(v2_response[:payload][:model_properties].to_json), JSON.parse(survey_question_model_properties(question).to_json))).to eq({})
    #   end
    # end

    # it 'for survey question choice create' do
    #   Sidekiq::Worker.clear_all
    #   Sidekiq::Testing.fake! do
    #     survey = create_dummy_survey
    #     question = create_survey_question({ survey_id: survey })
    #     survey_question_choice_first = create_survey_question_choice({survey_id: survey.id, survey_question_id: question.id, position: 1, emoticon: 301, rating: 0})
    #     v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
    #     v2_params.each { |x| x.deep_symbolize_keys! }
    #     v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyQuestionChoice' }.first[:args][0][:params]
    #     v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    #     v2_response = v2_obj.safe_send(:build_payload, v2_params)
    #     expect(JsonCompare.get_diff(JSON.parse(v2_response[:payload][:changes][:model_changes].to_json), JSON.parse(survey_question_choice_model_changes(survey_question_choice_first).to_json))).to eq({})
    #     expect(JsonCompare.get_diff(JSON.parse(v2_response[:payload][:model_properties].to_json), JSON.parse(survey_question_choice_model_properties(survey_question_choice_first).to_json))).to eq({})
    #   end
    # end

    it 'for survey result create' do
      create_dummy_survey
      ticket = create_ticket({ status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed'), requester_id: User.current.id, responder_id: 1 })
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(SurveyResult).to receive(:push_to_central_v2?).and_return(true)
        submit_ticket_survey(ticket)
        sresult = ticket.survey_results.last
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyResult' }.first[:args][0][:params]
        v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
        v2_response = v2_obj.safe_send(:build_payload, v2_params)
        v2_model_changes = JSON.parse(v2_response[:payload][:changes][:model_changes].to_json)
        expected_model_changes = JSON.parse(survey_result_model_changes(sresult).to_json)
        v2_model_changes.delete('updated_at')
        expected_model_changes.delete('updated_at')
        expect(JsonCompare.get_diff(v2_model_changes, expected_model_changes)).to eq({})
        v2_properties = JSON.parse(v2_response[:payload][:model_properties].to_json)
        expected_properties = JSON.parse(survey_result_model_properties(sresult).to_json)
        v2_properties.delete('updated_at')
        expected_properties.delete('updated_at')
        expect(JsonCompare.get_diff(v2_properties, expected_properties)).to eq({})
      end
    end
  end

  context "central data for new gen surveys" do

    it "feedback options for new survey" do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        @survey = create_v4_survey
        # test case for survey
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }

        feedback_options_data = @survey.blueprint.render_as_hash(@survey, view: :central_heavy_fields)
        feedback_options_data

        expect(feedback_options_data[:feedback_options][0][:id]).to eq(Survey::FEEDBACK_OPTIONS_V4[0][:id])
        expect(feedback_options_data[:feedback_options][1][:id]).to eq(Survey::FEEDBACK_OPTIONS_V4[1][:id])
        expect(feedback_options_data[:feedback_options][2][:id]).to eq(Survey::FEEDBACK_OPTIONS_V4[2][:id])

        # test case for survey question
        Sidekiq::Worker.clear_all
        @survey_question = create_survey_question({survey_id: @survey.id, question_properties: 4})

        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        question_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyQuestion' }.first[:args][0][:params]

        expect(question_params[:central_properties][:id]).to eql(@survey_question.id)
        expect(question_params[:central_properties][:question_type]).to eql('single_select')
        # test case for survey question choice
        Sidekiq::Worker.clear_all
        @survey_question_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 1, rating: 20})
        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        question_choice_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyQuestionChoice' }.first[:args][0][:params]

        expect(question_choice_params[:central_properties][:id]).to eq(@survey_question_choice_first.id)
        expect(question_choice_params[:central_properties][:deleted]).to eq(false)
        expect(question_choice_params[:central_properties][:rating]).to eq(20)
        expect(question_choice_params[:central_properties][:emoticon]).to eq(nil)
      end
    end
    # rubocop:disable Naming/VariableNumber
    # rubocop:disable Layout/EmptyLines
    # rubocop:disable RSpec/BeEql
    it "should work fine for survey result create" do

      @survey = create_v4_survey
      @survey_question = create_survey_question({survey_id: @survey.id, question_properties: 4})
      @survey_question_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 1, rating: 20})
      @survey_question_choice_second = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 2, rating: 10})
      @survey_question_choice_third = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 3, rating: 0})

      @survey_question_two = create_survey_question({survey_id: @survey.id, question_properties: 4})
      @survey_question2_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_two.id, position: 1, rating: 3})
      @survey_question2_choice_second = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_two.id, position: 2, rating: 2})
      @survey_question2_choice_third = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_two.id, position: 3, rating: 1})

      @survey_question_three = create_survey_question({survey_id: @survey.id, question_type: 3})

      @survey_question_four = create_survey_question({survey_id: @survey.id, question_type: 4, question_properties: 4})
      @survey_question4_choice_1 = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_four.id, rating: 10, option: "1"})
      @survey_question4_choice_2 = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_four.id, rating: 20, option: "2"})
      @survey_question4_choice_3 = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_four.id, rating: 30, option: "3"})
      @survey_question4_choice_4 = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_four.id, rating: 40, option: "4"})
      @survey_question4_choice_5 = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question_four.id, rating: 50, option: "5"})

      @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })

      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(SurveyResult).to receive(:push_to_central_v2?).and_return(true)
        sample_text_response = Faker::Name.name
        put :create_for_portal, params: { questionnaire_data: {
            @survey_question&.id.to_s => @survey_question_choice_first&.id ,
            @survey_question_two&.id.to_s => @survey_question2_choice_second&.id,
            @survey_question_three&.id.to_s => sample_text_response,
            @survey_question_four&.id.to_s => @survey_question4_choice_3&.id
        }, ticket_id: @ticket.display_id, survey_id: @survey.id }

        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyResult' }.first[:args][0][:params]

        expect(v2_params[:central_properties][:question_data].length).to eq(4)
        expect(v2_params[:central_properties][:question_data][0][:question][:id]).to eq(@survey_question.id)
        expect(v2_params[:central_properties][:question_data][0][:question][:type]).to eq('single_select')
        expect(v2_params[:central_properties][:question_data][0][:options][0][:id]).to eq(@survey_question_choice_first&.id)
        expect(v2_params[:central_properties][:question_data][0][:options][0][:choice_total_score]).to eq(20)
        expect(v2_params[:central_properties][:question_data][0][:options][0][:choice_acquired_score]).to eq(20)

        expect(v2_params[:central_properties][:question_data][1][:question][:id]).to eq(@survey_question_two.id)
        expect(v2_params[:central_properties][:question_data][1][:question][:type]).to eq('single_select')
        expect(v2_params[:central_properties][:question_data][1][:options][0][:id]).to eq(@survey_question2_choice_second&.id)
        expect(v2_params[:central_properties][:question_data][1][:options][0][:choice_total_score]).to eq(3)
        expect(v2_params[:central_properties][:question_data][1][:options][0][:choice_acquired_score]).to eq(2)

        expect(v2_params[:central_properties][:question_data][2][:question][:id]).to eq(@survey_question_three.id)
        expect(v2_params[:central_properties][:question_data][2][:question][:type]).to eq('text')
        expect(v2_params[:central_properties][:question_data][2][:text_response]).to eq(sample_text_response)

        expect(v2_params[:central_properties][:question_data][3][:question][:id]).to eq(@survey_question_four.id)
        expect(v2_params[:central_properties][:question_data][3][:question][:type]).to eq('rating_star')
        expect(v2_params[:central_properties][:question_data][3][:options][0][:id]).to eq(@survey_question4_choice_3&.id)
        expect(v2_params[:central_properties][:question_data][3][:options][0][:choice_total_score]).to eq(50)
        expect(v2_params[:central_properties][:question_data][3][:options][0][:choice_acquired_score]).to eq(30)

        expect(v2_params[:central_properties][:result_score][:acquired_score]).to eq(52)
        expect(v2_params[:central_properties][:result_score][:total_score]).to eq(73)

      end
    end

    it "should work fine for survey result when score is nil" do

      @survey = create_v4_survey
      @survey_question = create_survey_question({survey_id: @survey.id, question_properties: 4})
      @survey_question_choice_first = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 1})
      @survey_question_choice_second = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 2})
      @survey_question_choice_third = create_survey_question_choice({survey_id: @survey.id, survey_question_id: @survey_question.id, position: 3})

      @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })

      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(SurveyResult).to receive(:push_to_central_v2?).and_return(true)
        put :create_for_portal, params: { questionnaire_data: {
            @survey_question&.id.to_s => @survey_question_choice_first&.id ,
        }, ticket_id: @ticket.display_id, survey_id: @survey.id }

        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyResult' }.first[:args][0][:params]

        expect(v2_params[:central_properties][:question_data].length).to eq(1)
        expect(v2_params[:central_properties][:question_data][0][:question][:id]).to eq(@survey_question.id)
        expect(v2_params[:central_properties][:question_data][0][:question][:type]).to eq('single_select')
        expect(v2_params[:central_properties][:question_data][0][:options][0][:id]).to eq(@survey_question_choice_first&.id)
        expect(v2_params[:central_properties][:question_data][0][:options][0][:choice_total_score]).to eq(nil)
        expect(v2_params[:central_properties][:question_data][0][:options][0][:choice_acquired_score]).to eq(nil)

        expect(v2_params[:central_properties][:result_score]).to eq(nil)

      end
    end
  end

  context "Verify central payload for migrated surveys" do
    it "test central params for migrated survey" do

      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        @survey = create_migrated_survey
        @primary_question = @survey.survey_questions[0]
        @followup_question = @survey.survey_questions[1]
        @ticket = create_ticket({ status: 2, requester_id: User.current.id, responder_id: 1 })

        sample_text_response = Faker::Name.name
        put :create_for_portal, params: { questionnaire_data: { @primary_question&.id.to_s => @primary_question.survey_question_choices[0]&.id, @followup_question&.id => sample_text_response },
            ticket_id: @ticket.display_id,
            survey_id: @survey.id }

        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        survey_central_data = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Survey' }.first[:args][0][:params]
        survey_central_data
        feedback_options_data = @survey.blueprint.render_as_hash(@survey, view: :central_heavy_fields)
        expect(feedback_options_data[:feedback_options][0][:id]).to eq(301)
        expect(feedback_options_data[:feedback_options][0][:sentiment]).to eq('unhappy')
        expect(feedback_options_data[:feedback_options][1][:id]).to eq(201)
        expect(feedback_options_data[:feedback_options][1][:sentiment]).to eq('neutral')
        expect(feedback_options_data[:feedback_options][2][:id]).to eq(101)
        expect(feedback_options_data[:feedback_options][2][:sentiment]).to eq('happy')

        # test question central payload
        question_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyQuestion' }.first[:args][0][:params]

        expect(question_params[:central_properties][:id]).to eql(@primary_question.id)
        expect(question_params[:central_properties][:question_type]).to eql('single_select')

        # test question choice central payload
        question_choice_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyQuestionChoice' }.first[:args][0][:params]

        expect(question_choice_params[:central_properties][:id]).to eq(@primary_question.survey_question_choices[0]&.id)
        expect(question_choice_params[:central_properties][:deleted]).to eq(false)
        expect(question_choice_params[:central_properties][:emoticon]).to eq(301)

        # test question result central payload
        allow_any_instance_of(SurveyResult).to receive(:push_to_central_v2?).and_return(true)
        Sidekiq::Worker.clear_all
        sample_text_response = Faker::Name.name
        put :create_for_portal, params: { questionnaire_data: { @primary_question&.id.to_s => @primary_question.survey_question_choices[0]&.id, @followup_question&.id => sample_text_response },
            ticket_id: @ticket.display_id,
            survey_id: @survey.id }

        v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
        v2_params.each { |x| x.deep_symbolize_keys! }
        survey_central_data = v2_params.select { |x| x[:args][0][:params][:class_name] == 'SurveyResult' }.first[:args][0][:params]

        expect(survey_central_data[:central_properties][:rating]).to eq(301)
        expect(survey_central_data[:central_properties][:question_data][0][:question][:id]).to eql(@primary_question.id)
        expect(survey_central_data[:central_properties][:question_data][0][:options][0][:choice_total_score]).to eql(2)
        expect(survey_central_data[:central_properties][:question_data][0][:options][0][:choice_acquired_score]).to eql(0)

        expect(survey_central_data[:central_properties][:question_data][1][:question][:id]).to eql(@followup_question.id)
        expect(survey_central_data[:central_properties][:question_data][1][:text_response]).to eql(sample_text_response)
      end
    end
    # rubocop:enable Naming/VariableNumber
    # rubocop:enable Layout/EmptyLines
    # rubocop:enable RSpec/BeEql
  end
end

