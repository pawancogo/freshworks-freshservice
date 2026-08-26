# spec/controllers/itil/csat_response_controller_spec.rb
require 'rails_helper'
include SurveysTestHelper

RSpec.describe Itil::CsatResponseController, type: :controller do
  let(:account) { Account.current }
  let(:item_response_data) { { key: 'value' } }
  let(:item) { instance_double('SurveyResult',
    id: 1,
    account: account,
    survey: survey,
    response_data: nil     ) } 
  let(:survey) { create_survey }

  before do
    allow(controller).to receive(:current_account).and_return(account)
    allow(Survey).to receive(:migrated_survey?).and_return(true)
    allow(controller).to receive(:render_view)
    allow(SurveyHelper).to receive(:stitched_response_data).with(item).and_return(item_response_data)
    allow(item).to receive(:old_survey_version?).and_return(false)
    allow(item).to receive(:new_survey_version?).and_return(true)
    allow(item).to receive(:updated_at).and_return(Time.current)
    allow(item).to receive(:survey_score).and_return(10)
  end

  describe 'GET #show' do
    it 'renders the response_data view with stitched response data' do
      controller = Itil::CsatResponseController.new
      response_data = { key: 'value' }
      allow(item).to receive(:survey).and_return(survey)
      allow(item).to receive(:ss_response_id).and_return(nil)
      expect(controller).to receive(:render).with("/response", {:status=>200})
      allow(survey).to receive(:migrated_survey?).and_return(true)
      allow(SurveyHelper).to receive(:stitched_response_data).and_return({ key: 'value' })
      expect(item).to receive(:response_data=).with(response_data)
      controller.instance_variable_set(:@item, item)
      controller.send(:show)
    end

    it 'renders the response_data view with response data' do
      controller = Itil::CsatResponseController.new
      response_data = { key: 'value' }
      allow(item).to receive(:survey).and_return(survey)
      allow(item).to receive(:ss_response_id).and_return(nil)
      allow(survey).to receive(:migrated_survey?).and_return(false)
      allow(SurveyHelper).to receive(:stitched_response_data).and_return(response_data)
      expect(item).to_not receive(:response_data=).with(response_data)
      expect(controller).to receive(:render).with("/response", {:status=>200})
      controller.instance_variable_set(:@item, item)
      controller.send(:show)
    end
  end

  describe 'private #scoper' do
    it 'returns survey_results for the current account' do
      controller_instance = described_class.new
      allow(controller_instance).to receive(:current_account).and_return(account)
      survey_result = double('SurveyResult', account: account)
      other_survey_result = double('SurveyResult', account: double('OtherAccount'))
      allow(controller_instance).to receive_message_chain(:current_account, :survey_results).and_return([survey_result, other_survey_result])
      result = controller_instance.send(:scoper)
      expect(result).to include(survey_result)
    end
  end
end
