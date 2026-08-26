# frozen_string_literal: true

require 'spec_helper'

describe SurveyBlueprint do
  include TicketHelper
  include GroupHelper
  include SurveysHelper
  include CentralMethodsHelper

  describe 'SurveyBlueprint' do

    before_all do
      @group = create_group(@account, {name: 'survey'})
      @user = create_dummy_customer
      @user.make_current
      @survey = create_dummy_survey
    end

    it 'should render public_show_view fields' do
      expected_keys = %w(name active question user_id thank_you_message order_of_options survey_trigger_event regulate_count regulate_expiry migrated_survey options)
      @survey.config[:options] = nil
      json = SurveyBlueprint.render_as_json(@survey, view: :public_show_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should transform question to follow_up_question and sanitize HTML in options' do
      survey = create_dummy_survey
      survey.config[:options] = [
        { code: 101, text: 'GOOD', question: '<p>How can we improve?</p>' },
        { code: 201, text: 'BAD', question: '<script>alert("test")</script>What went wrong?' }
      ]
      json = SurveyBlueprint.render_as_json(survey, view: :public_show_view)
      options = json['options']
      expect(options['option_1']).not_to have_key('question')
      expect(options['option_1']['follow_up_question']).to eq(' How can we improve? ')
      expect(options['option_2']).to have_key('follow_up_question')
      expect(options['option_2']).not_to have_key('question')
      expect(options['option_2']['follow_up_question']).to eq('What went wrong?')
    ensure
      survey.destroy
    end

    it 'should render private_show_view fields - when csat_v4 is enabled' do
      expected_keys = %w(name active question user_id thank_you_message order_of_options survey_trigger_event regulate_count regulate_expiry migrated_survey options)
      @survey.config[:options] = nil
      json = SurveyBlueprint.render_as_json(@survey, view: :private_show_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
    end

    it 'should render notification_view fields - survey is sent on ticket closure' do
      expected_keys = [:notification]
      survey = create_dummy_survey
      params = survey.attributes
      params.deep_symbolize_keys!
      params[:send_while] = 'Ticket Closure'
      json = SurveyBlueprint.render_as_hash(params, {view: :notification_view, root: nil})
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render notification_view fields - survey is sent on ticket closure - when email notification is not present' do
      expected_keys = [:notification]
      survey = create_dummy_survey
      params = survey.attributes
      params.deep_symbolize_keys!
      params[:send_while] = 'Ticket Closure'
      ticket_closed = Itil::EmailNotification::TICKET_CLOSED
      Itil::EmailNotification::TICKET_CLOSED = 10000
      json = SurveyBlueprint.render_as_hash(params, {view: :notification_view, root: nil})
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      Itil::EmailNotification::TICKET_CLOSED = ticket_closed
      survey.destroy
    end

    it 'should render notification_view fields - survey is sent on ticket resolution' do
      expected_keys = [:notification]
      survey = create_dummy_survey
      params = survey.attributes
      params.deep_symbolize_keys!
      params[:send_while] = 'Ticket Resolution'
      json = SurveyBlueprint.render_as_hash(params, {view: :notification_view, root: nil})
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render notification_view fields - survey is sent on ticket resolution - when email notification is not present' do
      expected_keys = [:notification]
      survey = create_dummy_survey
      params = survey.attributes
      params.deep_symbolize_keys!
      params[:send_while] = 'Ticket Resolution'
      ticket_resolved = Itil::EmailNotification::TICKET_RESOLVED
      Itil::EmailNotification::TICKET_RESOLVED = 10000
      json = SurveyBlueprint.render_as_hash(params, {view: :notification_view, root: nil})
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      Itil::EmailNotification::TICKET_RESOLVED = ticket_resolved
      survey.destroy
    end

    it 'should render notification_view fields - survey is sent on change resolution' do
      expected_keys = [:notification]
      survey = create_dummy_survey
      params = survey.attributes
      params.deep_symbolize_keys!
      params[:send_while] = 'Change Resolution'
      json = SurveyBlueprint.render_as_hash(params, {view: :notification_view, root: nil})
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render support_show fields - when options is empty' do
      expected_keys = %w(question thanks_message choices csat_link_text questionnaire)
      survey = create_dummy_survey
      survey.config[:options] = {}
      json = SurveyBlueprint.render_as_json(survey, view: :support_show)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
    end

    it 'should render support_show fields - when csat_v4 is enabled' do
      expected_keys = %w(question thanks_message choices csat_link_text questionnaire)
      survey = create_dummy_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})
      text_question = create_survey_question({survey_id: survey.id, question_type: 3})

      survey.config[:followup_map] = {301 => choice_question&.id, 201 => text_question&.id}
      survey.save!

      json = SurveyBlueprint.render_as_json(survey, view: :support_show)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
    end

    it 'should render support_show fields - when survey questions are migrated to csat_v4' do
      expected_keys = %w(question thanks_message choices csat_link_text questionnaire)
      survey = create_dummy_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})
      text_question = create_survey_question({survey_id: survey.id, question_type: 3})

      survey.config[:primary_question_id] = choice_question&.id
      survey.config[:followup_map] = {201 => text_question&.id}
      survey.save!

      json = SurveyBlueprint.render_as_json(survey, view: :support_show)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render support_show fields - when survey questions are migrated to csat_v4 - when followup_map is blank' do
      expected_keys = %w(question thanks_message choices csat_link_text questionnaire)
      survey = create_dummy_survey

      choice_question = create_survey_question({survey_id: survey.id, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 1, rating: 20})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 2, rating: 10})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: choice_question.id, position: 3, rating: 0})

      survey.config[:primary_question_id] = choice_question&.id
      survey.config[:followup_map] = {}
      survey.save!

      json = SurveyBlueprint.render_as_json(survey, view: :support_show)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render public_index_view fields' do
      expected_keys = %w(name active user_id)
      json = SurveyBlueprint.render_as_json(@survey, view: :public_index_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render default_survey_view fields' do
      expected_keys = [:order, :options, :thanks_msg]
      survey = create_dummy_survey
      params = survey.attributes
      params.deep_symbolize_keys!
      params[:survey_type] = 2
      json = SurveyBlueprint.render_as_hash(params, {view: :default_survey_view, root: nil})
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render private_index_view fields - survey is sent on ticket closure' do
      expected_keys = %w(name active user_name user_link notification)
      survey = create_dummy_survey
      survey.send_while = SurveyConstants::SURVEY_SEND_WHILE['Ticket Closure']
      json = SurveyBlueprint.render_as_json(survey, view: :private_index_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render private_index_view fields - survey is sent on ticket closure - when email notification is not present' do
      expected_keys = %w(name active user_name user_link notification)
      survey = create_dummy_survey
      survey.send_while = SurveyConstants::SURVEY_SEND_WHILE['Ticket Closure']
      ticket_closed = Itil::EmailNotification::TICKET_CLOSED
      Itil::EmailNotification::TICKET_CLOSED = 10000
      json = SurveyBlueprint.render_as_json(survey, view: :private_index_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
      Itil::EmailNotification::TICKET_CLOSED = ticket_closed
    end

    it 'should render private_index_view fields - survey is sent on ticket resolution' do
      expected_keys = %w(name active user_name user_link notification)
      survey = create_dummy_survey
      survey.send_while = SurveyConstants::SURVEY_SEND_WHILE['Ticket Resolution']
      json = SurveyBlueprint.render_as_json(survey, view: :private_index_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render private_index_view fields - survey is sent on ticket resolution - when email notification is not present' do
      expected_keys = %w(name active user_name user_link notification)
      survey = create_dummy_survey
      survey.send_while = SurveyConstants::SURVEY_SEND_WHILE['Ticket Resolution']
      ticket_resolved = Itil::EmailNotification::TICKET_RESOLVED
      Itil::EmailNotification::TICKET_RESOLVED = 10000
      json = SurveyBlueprint.render_as_json(survey, view: :private_index_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
      Itil::EmailNotification::TICKET_RESOLVED = ticket_resolved
    end

    it 'should render private_index_view fields - survey is sent on change resolution' do
      expected_keys = %w(name active user_name user_link notification)
      survey = create_dummy_survey
      survey.send_while = SurveyConstants::SURVEY_SEND_WHILE['Change Resolution']
      survey.user = nil
      json = SurveyBlueprint.render_as_json(survey, view: :private_index_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render private_v4_show_support_view fields - when csat_link_text is present' do
      expected_keys = %w(name active widget_type migrated_survey primary_question_id survey_questions)
      survey = create_dummy_survey
      survey.config[:csat_link_text] = 'csat_link_text'
      json = SurveyBlueprint.render_as_json(survey, view: :private_v4_show_support_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render private_v4_show_support_view fields - when csat_link_question is present' do
      expected_keys = %w(name active csat_link_question widget_type migrated_survey primary_question_id survey_questions)
      survey = create_dummy_survey
      survey.config[:csat_link_question] = 101
      json = SurveyBlueprint.render_as_json(survey, view: :private_v4_show_support_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render private_v4_show_support_view fields - when widget is empty' do
      expected_keys = %w(name active widget_type migrated_survey primary_question_id survey_questions)
      json = SurveyBlueprint.render_as_json(@survey, view: :private_v4_show_support_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render private_v4_show_view fields' do
      expected_keys = %w(name active)
      survey = create_dummy_survey
      thanks_img = Helpdesk::Attachment.new
      thanks_img.save
      survey.thanks_img = thanks_img
      survey.config[:regulate] = {count: 1, expiry: Time.zone.now}
      json = SurveyBlueprint.render_as_json(survey, view: :private_v4_show_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render private_v4_show_view fields - when rule_data is present' do
      expected_keys = %w(name active)
      survey = create_dummy_survey
      survey.config[:rule_data] = [{'condition' => [{'operator' => 1}], 'action' => [{'name' => 1}]}]
      json = SurveyBlueprint.render_as_json(survey, view: :private_v4_show_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end

    it 'should render private_v4_show_view fields - when rule_data is present' do
      expected_keys = %w(name active)
      survey = create_dummy_survey

      survey_question_one = create_survey_question({survey_id: survey.id, question_type: 1, question_properties: 0})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: survey_question_one.id, option: '1'})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: survey_question_one.id, option: '1'})

      survey_question_four = create_survey_question({survey_id: survey.id, question_type: 4, question_properties: 4})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: survey_question_four.id, rating: 10, option: '1'})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: survey_question_four.id, rating: 20, option: '2'})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: survey_question_four.id, rating: 30, option: '3'})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: survey_question_four.id, rating: 40, option: '4'})
      create_survey_question_choice({survey_id: survey.id, survey_question_id: survey_question_four.id, rating: 50, option: '5'})

      json = SurveyBlueprint.render_as_json(survey, view: :private_v4_show_view)
      (json.keys & expected_keys).should be_eql(expected_keys)
    ensure
      survey.destroy
    end
  end
end
