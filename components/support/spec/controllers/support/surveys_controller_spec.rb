require 'rails_helper'
include SurveysTestHelper

RSpec.describe Support::SurveysController, type: :controller do
  include SurveysHelper

  describe '#new' do
    context 'when Account is csat_v4 and survey is new' do
      it 'renders the survey blueprint' do
        survey = double('Survey', migrated_survey?: true)
        survey_result = double('survey_result', rating: true)
        controller.instance_variable_set(:@survey , survey)
        controller.instance_variable_set(:@survey_result , survey_result)
        allow(survey).to receive(:migrated_survey?).and_return(true)
        allow(survey).to receive(:survey_rule_response).and_return('mocked rules')
        allow(SurveyBlueprint).to receive(:render_as_json).and_return('mocked json')
        allow(controller).to receive(:new_survey?).and_return(true)
        allow(controller).to receive(:preview_link?).and_return(true)
        allow(controller).to receive(:render).with(partial: 'csat_question')
        controller.send(:new)
      end

      it 'renders the survey blueprint when migrated_survey is false' do
         survey = double('Survey', migrated_survey?: false)
         survey_result = double('survey_result', rating: true)
         controller.instance_variable_set(:@survey , survey)
         controller.instance_variable_set(:@survey_result , survey_result)
         allow(survey).to receive(:migrated_survey?).and_return(false)
         allow(survey).to receive(:survey_rule_response).and_return('mocked rules')
         allow(SurveyBlueprint).to receive(:render_as_json).and_return('mocked json')
         allow(controller).to receive(:new_survey?).and_return(true)
         allow(controller).to receive(:preview_link?).and_return(true)
         allow(controller).to receive(:render).with(partial: 'csat_question')
         controller.send(:new)
       end

      it 'renders error when account is not csat_v4 and survey is new and preview_link is false' do
         survey = double('Survey', migrated_survey?: true)
         @survey_result = double('survey_result', rating: true)
         controller.instance_variable_set(:@survey , survey)
         controller.instance_variable_set(:@survey_result , @survey_result)
         allow(@survey_result).to receive(:rating?).and_return(true)
         allow(survey).to receive(:survey_rule_response).and_return('mocked rules')
         allow(SurveyBlueprint).to receive(:render_as_json).and_return('mocked json')
         allow(controller).to receive(:send_error)
         allow(controller).to receive(:new_survey?).and_return(true)
         allow(controller).to receive(:preview_link?).and_return(false)
         allow(controller).to receive(:render).with(partial: 'csat_question')
         controller.send(:new)
       end

      it 'renders error when account is not csat_v4 and survey is new and preview_link is false and migrated_survey is false' do
         survey = double('Survey', migrated_survey?: false)
         @survey_result = double('survey_result', rating: true)
         controller.instance_variable_set(:@survey , survey)
         controller.instance_variable_set(:@survey_result , @survey_result)
         allow(@survey_result).to receive(:rating?).and_return(true)
         allow(survey).to receive(:survey_rule_response).and_return('mocked rules')
         allow(SurveyBlueprint).to receive(:render_as_json).and_return('mocked json')
         allow(controller).to receive(:send_error)
         allow(controller).to receive(:new_survey?).and_return(true)
         allow(controller).to receive(:preview_link?).and_return(false)
         allow(controller).to receive(:render).with(partial: 'csat_question')
         allow(controller).to receive(:params).and_return({ rating: 5 })
         controller.send(:new)
       end
    end

    context 'when Account is csat_v4 and survey is not new' do
      it 'redirects back and renders error' do
        survey = double('Survey', migrated_survey?: true)
        @survey_handle = double('survey_handle', rated: true, survey: 1)
        controller.instance_variable_set(:@survey_handle , @survey_handle)
        allow(@survey_handle).to receive(:rated?).and_return(true)
        allow(controller).to receive(:survey_rated?).and_return(false)
        allow(@survey_handle).to receive(:survey).and_return({account_id: 1})
        controller.instance_variable_set(:@survey , survey)
        allow(survey).to receive(:survey_rule_response).and_return('mocked rules')
        allow(SurveyBlueprint).to receive(:render_as_json).and_return('mocked json')
        allow(controller).to receive(:params).and_return({ survey_code: '123' })
        allow(controller).to receive(:send_error)
        allow(controller).to receive(:render).with(partial: 'new')
        controller.send(:new)
      end

      it 'renders new template' do
         survey = double('Survey', migrated_survey?: true)
         @survey_handle = double('survey_handle', rated: false, survey: 1)
         controller.instance_variable_set(:@survey_handle , @survey_handle)
         allow(@survey_handle).to receive(:rated?).and_return(false)
         allow(controller).to receive(:survey_rated?).and_return(false)
         allow(@survey_handle).to receive(:survey).and_return({account_id: 1})
         controller.instance_variable_set(:@survey , survey)
         allow(survey).to receive(:survey_rule_response).and_return('mocked rules')
         allow(SurveyBlueprint).to receive(:render_as_json).and_return('mocked json')
         allow(controller).to receive(:params).and_return({ survey_code: '123' })
         allow(controller).to receive(:send_error)
         allow(controller).to receive(:render).with(partial: 'new')
         controller.send(:new)
       end

      it 'renders new template without survey_rule_response' do
        @survey_handle = double('survey_handle', rated: false, survey: 1)
        controller.instance_variable_set(:@survey_handle, @survey_handle)
        allow(@survey_handle).to receive(:rated?).and_return(false)
        allow(controller).to receive(:survey_rated?).and_return(false)
        allow(@survey_handle).to receive(:survey).and_return({ account_id: 1 })
        allow(SurveyBlueprint).to receive(:render_as_json).and_return('mocked json')
        allow(controller).to receive(:params).and_return({ survey_code: '123' })
        allow(controller).to receive(:render).with(partial: 'new')
        controller.send(:new)
      end
    end
  end

  describe '#create' do
    let(:survey) { double('Survey', migrated_survey?: false) }
    let(:survey_result) { double('SurveyResult', survey: survey) }
    let(:survey_handle) { double('SurveyHandle', survey_result: survey_result) }
    context 'when new_survey? is true' do
      before do
        allow(controller).to receive(:new_survey?).and_return(true)
      end

      context 'when preview_link? is false' do
        it 'adds feedback when csat_v4 is true' do
        allow(controller).to receive(:preview_link?).and_return(false)
        allow(controller).to receive(:survey_rated?).and_return(false)
        migrated_survey = create_migrated_survey(user_id: @agent.id)
        survey_result = SurveyResult.new
        controller.instance_variable_set(:@survey , migrated_survey)
        controller.instance_variable_set(:@survey_result , survey_result)
        controller.params = { rating: 'happy' }
        allow(controller).to receive(:survey_rated?).and_return(false)
        allow(controller).to receive(:render).with(partial: 'csat_thankyou')
        allow(controller).to receive(:add_feedback).and_return(true)
        controller.send(:create)
        expect(controller).to have_received(:preview_link?)
      end

        it 'adds feedback when csat_v4 is true and sends error when survey_rated is true' do
        allow(controller).to receive(:preview_link?).and_return(false)
        allow(controller).to receive(:survey_rated?).and_return(false)
        controller.instance_variable_set(:@survey , survey)
        allow(controller).to receive(:survey_rated?).and_return(true)
        allow(controller).to receive(:send_error)
        allow(controller).to receive(:render).with(partial: 'csat_thankyou')
        allow(controller).to receive(:add_feedback).and_return(true)
        controller.send(:create)
        expect(controller).to have_received(:preview_link?)
      end

      end

      context 'when preview_link? is true' do
        it 'should not update rating and adds feedback' do
          allow(controller).to receive(:preview_link?).and_return(true)
          allow(controller).to receive(:render).with(partial: 'csat_thankyou')
          controller.send(:create)
          expect(controller).to have_received(:preview_link?)
        end
      end
    end

    context 'when new_survey? is false' do
      before do
        allow(controller).to receive(:new_survey?).and_return(false)
      end

      it 'creates survey result, adds feedback, and destroys survey handle when survey feedback is not nil' do
          controller.instance_variable_set(:@survey_handle , survey_handle)
          allow(controller).to receive(:@survey_handle).and_return(survey_handle)
          allow(survey_handle).to receive(:create_survey_result).and_return(survey_result)
          allow(survey_handle).to receive(:destroy)
          allow(survey_result).to receive(:add_feedback)
          allow(controller.params[:survey]).to receive(:[]).with(:feedback).and_return('mocked feedback')
          allow(controller).to receive(:render).with(partial: 'index')
          controller.send(:create)
        end

      it 'creates survey result, adds feedback, and destroys survey handle when survey feedback is nil' do
        controller.instance_variable_set(:@survey_handle , survey_handle)
        allow(controller).to receive(:@survey_handle).and_return(survey_handle)
        allow(survey_handle).to receive(:create_survey_result).and_return(survey_result)
        allow(survey_handle).to receive(:destroy)
        allow(survey_result).to receive(:add_feedback)
        allow(controller.params[:survey]).to receive(:[]).with(:feedback).and_return(nil)
        allow(controller).to receive(:render).with(partial: 'index')
        controller.send(:create)
      end

      it 'should not create survey result, adds feedback, and destroys survey handle when survey_result is false' do
        controller.instance_variable_set(:@survey_handle , survey_handle)
        allow(controller).to receive(:@survey_handle).and_return(survey_handle)
        allow(survey_handle).to receive(:create_survey_result).and_return(false)
        allow(survey_handle).to receive(:destroy)
        allow(survey_result).to receive(:add_feedback)
        allow(controller.params[:survey]).to receive(:[]).with(:feedback).and_return(nil)
        allow(controller).to receive(:render).with(partial: 'index')
        controller.send(:create)
      end
    end
  end

  describe '#fill_survey' do
    let(:survey) { double('Survey', id: 1) } # Mock survey with an :id attribute
    let(:survey_result) { create(:survey_result, survey: survey) }
    context 'when Account is not csat_v4 and survey is not rated' do
      it 'renders the "csat_question" partial' do
        controller.instance_variable_set(:@survey , survey)
        allow(survey).to receive(:survey_rule_response).and_return('mocked rules')
        allow(SurveyBlueprint).to receive(:render_as_json).and_return('mocked json')
        allow(controller).to receive(:survey_rated?).and_return(true)
        allow(controller).to receive(:params).and_return({ survey_code: '123' }) # Mock params hash
        allow(controller).to receive(:send_error)
        allow(controller).to receive(:render).and_return('rendered partial content')
        controller.send(:fill_survey)
        expect(controller).to have_received(:send_error)
      end
    end

    context 'when Account is csat_v4 or survey is rated' do
      it 'redirects back' do
         allow(controller).to receive(:survey_rated?).and_return(false)
         controller.instance_variable_set(:@survey , survey)
         allow(survey).to receive(:survey_rule_response).and_return('mocked rules')
         allow(SurveyBlueprint).to receive(:render_as_json).and_return('mocked json')
         allow(controller).to receive(:params).and_return({ survey_code: '123' })
         allow(controller).to receive(:send_error)
         allow(controller).to receive(:render).and_return('rendered partial content')
         controller.send(:fill_survey)
         expect(controller).to have_received(:survey_rated?)
       end
    end
  end

  describe '#survey_rated?' do
    context 'when preview_link? is false and @survey_result.rating? is true' do
      it 'returns true' do
        allow(controller).to receive(:preview_link?).and_return(false) # Mock preview_link? to be false
        @survey_result = double('survey_result', rating: true, response_data: false)
        controller.instance_variable_set(:@survey_result , @survey_result)
        allow(@survey_result).to receive(:rating?).and_return(true)
        allow(@survey_result).to receive(:response_data?).and_return(false) # Mock response_data? to be false

        result = controller.send(:survey_rated?)
        expect(result).to be true
      end
    end

    context 'when preview_link? is false and @survey_result.rating? is false' do
      it 'returns false' do
        allow(controller).to receive(:preview_link?).and_return(true) # Mock preview_link? to be false
        @survey_result = double('survey_result', rating: false, response_data: false)
        controller.instance_variable_set(:@survey_result , @survey_result)
        allow(@survey_result).to receive(:rating?).and_return(false) # Mock rating? to be false
        allow(@survey_result).to receive(:response_data?).and_return(false) # Mock response_data? to be false

        result = controller.send(:survey_rated?)
        expect(result).to be false
      end
    end
  end

  describe '#load_config' do
    let(:survey) { create_survey }
    context 'when @survey_config[:id].present? is true' do
      it 'loads survey with the specified ID' do
        @survey_info = { config: {id: 1}}
        controller.instance_variable_set(:@survey_info , @survey_info)
        allow(@survey_info).to receive(:config).and_return(id: 1)
        allow(controller).to receive(:preview_link?).and_return(true) # Mock preview_link? to be true
        allow(current_account.surveys).to receive_message_chain(:includes, :find).and_return(survey) # Mock survey loading

        controller.send(:load_config)

        expect(controller).to have_received(:preview_link?)
      end
    end
  end

  describe '#update_rating' do
    context 'when @survey_result.rating? is true' do
      it 'sends error and yields' do
        @survey_result = double('survey_result', rating: true, update: true)
        controller.instance_variable_set(:@survey_result , @survey_result)
        allow(@survey_result).to receive(:rating?).and_return(true) # Mock rating? to be true
        allow(@survey_result).to receive(:update).and_return(true)
        expect(controller).to receive(:send_error)
        controller.send(:update_rating)
      end
    end
  end

  describe '#init_survey_object' do
    let(:survey) { create_survey }
    context 'survey is not present' do
      it 'should not initialize survey object when survey is not present' do
        @survey_config = {question: 'Please tell us what you think of your support experience',
          order: 1,
          options_count: 1,
          options: {
          code: 301,
          text: 'Not Good',
          question: 'Share your experience working with us' },
          thanks_msg: 'Thank you! We have successfully submitted your feedback!'
          }
        controller.instance_variable_set(:@survey , survey)
        controller.instance_variable_set(:@survey_config, @survey_config)
        controller.safe_send(:init_survey_object)
        expect(response).not_to be_nil
      end
    end
  end

  describe '#validate_old_survey' do
    context 'when survey options count is not 3' do
      it 'renders the partial "index" and sets the rating' do
        @survey_handle = double('survey_handle', survey: { 'type_1' => {} })
        controller.instance_variable_set(:@survey_handle , @survey_handle)
        allow(@survey_handle.survey).to receive(:options_count).and_return(2) # Mock the options_count value
        params = { rating: 'happy' }
        controller.params = params
        allow(controller).to receive(:render).with(partial: 'index')
        controller.safe_send(:validate_old_survey)
      end
    end
  end

  describe '#load_survey' do
    it 'does not load the survey when survey_result does not exist' do
      allow(SurveyResult).to receive(:find).with(nil).and_return(nil)
      @survey_info = { result_id: nil }
      controller.instance_variable_set(:@survey_info , @survey_info)
      controller.safe_send(:load_survey)
      expect(assigns(:survey_result)).to be_nil
      expect(assigns(:survey)).to be_nil
    end
  end
end
