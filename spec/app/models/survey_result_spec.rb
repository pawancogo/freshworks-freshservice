# spec/models/survey_question_spec.rb
require 'rails_helper'

RSpec.describe SurveyResult, type: :model do
  include SurveysHelper
  include TicketHelper

  let(:ticket) { create_ticket }

    describe '#survey model specs' do
      it 'Test survey model methods' do
        survey = Survey.new
        survey.save
        survey_result = SurveyResult.new(extracted_rating: 1, survey: survey)
        survey_result.get_small_img_class
        survey_result.save
        survey = Survey.new
        survey_result = SurveyResult.new(extracted_rating: 3, survey: survey)
        survey_result.get_small_img_class
        survey = Survey.new
        survey_result = SurveyResult.new(survey: survey)
        survey_result.get_small_img_class
        survey = Survey.new
        survey_result = SurveyResult.new(rating: 1, survey: survey)
        survey_result.get_small_img_class
        survey = Survey.new
        survey_result = SurveyResult.new(rating: 3, survey: survey)
        survey_result.get_small_img_class
        survey_result.as_json
        survey = create_dummy_survey({user_id: 1})
        create_survey_result({survey_id: survey.id, user_id: 1})
        Account.current.survey_results.agent("")
        Account.current.survey_results.group_scope("")
        Account.current.survey_results.portal("")
        Account.current.survey_results.remarks("")
        res = Account.current.survey_results
        res.each { |x| x.update(rating: 301) }
        allow_any_instance_of(Survey).to receive(:options_count).and_return(2)
        allow_any_instance_of(Survey).to receive(:feedback_text).and_return(true)
        survey_reports = res.paginate(page: 1, per_page: 150, total_entries: 2500)
        current_account.survey_results.generate_reports_list(survey_reports, Survey::AGENT, 'name', survey)
        current_account.survey_results.generate_reports_list(survey_reports, Survey::AGENT, 'total', survey)
      end
    end

  context 'ss survey result' do
    it 'should verify feedback text return ss response' do
      survey_result = create_csat_survey_result(ticket)
      survey_result.response_data = survey_result.response_data.merge({ score_data: { acquired_score: 10, total_score: 15 }})
      survey_result.save(validate: false)
      expect(survey_result.feedback_text).to eq('10/15')
    end

    it 'should verify feedback text return ss response - score empty case' do
      survey_result = create_csat_survey_result(ticket)
      expect(survey_result.feedback_text).to be_nil
    end
  end

  describe '#add_feedback' do
    it 'stores plain text in body and html in body_html' do
      survey_result = create_survey_result(ticket_id: ticket.id, user_id: ticket.requester_id)
      feedback = '<div>Hello <b>Requester</b></div>'
      survey_result.add_feedback(feedback)
      survey_result.reload
      note = survey_result.remark_note
      expect(note).to be_present
      expect(note.note_body.body).to eq('Hello Requester')
      expect(Nokogiri::HTML(note.note_body.body_html).to_html).to eq(Nokogiri::HTML(feedback).to_html)
    end
  end
end
