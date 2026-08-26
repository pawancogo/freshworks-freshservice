# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Csat::SurveyService, type: :service do
  let(:service) { described_class.new(action: action, params: request_params) }
  let(:user) { double('User', id: 1, language: 'en') }

  before(:each) do
    allow(service).to receive(:survey_serv_claims).and_return({})
    allow(service).to receive(:payload_with_user_privileges).and_return({})
  end

  describe '#list' do
    let(:action) { :list }
    let(:request_params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }
    let(:response) { double('Response', status: 200, body: { success: true }) }

    it 'should verify workspace_id is passed as request params' do
      params = {
        state: ::Csat::Constants::STATUS_ACTIVE_PAUSE_SURVEYS,
        page_size: ::ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page],
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        include_questions: false,
        include_translations: false
      }
      expect(service).to receive(:make_client_request).with(
        config_endpoint_key: :surveys,
        params: params,
        method: 'get',
        payload: {},
        headers: { 'ss-workspace-id' => '2' }
      ).and_return(response)
      service.call
    end
  end

  describe '#count' do
    let(:action) { :count }
    let(:request_params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

    it 'should verify response is 200' do
      response = double('Response', status: 200, body: { success: true })
      expect(service).to receive(:make_client_request).with(
        config_endpoint_key: :surveys_count,
        method: 'get',
        payload: {},
        headers: { 'ss-workspace-id' => 1 }
      ).and_return(response)
      service.call
    end

    it 'should verify response is 400' do
      response = double('Response', status: 400, body: { success: true })
      expect(service).to receive(:make_client_request).with(
        config_endpoint_key: :surveys_count,
        method: 'get',
        payload: {},
        headers: { 'ss-workspace-id' => 1 }
      ).and_return(response)
      service.call
    end
  end

  describe '#email_embed' do
    let(:action) { :email_embed }
    let(:request_params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

    it 'should verify response is 200 when language is not sent' do
      response = double('Response', status: 200, body: { success: true })
      service.request_params[:survey_id] = Time.now.to_i
      service.request_params[:survey_collector_id] = Time.now.to_i
      allow(User).to receive(:current).and_return(nil)
      expect(service).to receive(:make_client_request).with(
        config_endpoint_key: :surveys_email_embed,
        body: { survey_id: service.request_params[:survey_id], survey_collector_id: service.request_params[:survey_collector_id], language: nil },
        method: 'post',
        payload: {},
        params: nil
      ).and_return(response)
      service.call
    end

    it 'should verify response is 200 when language is not sent and current user is set' do
      response = double('Response', status: 200, body: { success: true })
      allow(User).to receive(:current).and_return(user)
      service.request_params[:survey_id] = Time.now.to_i
      service.request_params[:survey_collector_id] = Time.now.to_i
      expect(service).to receive(:make_client_request).with(
        config_endpoint_key: :surveys_email_embed,
        body: { survey_id: service.request_params[:survey_id], survey_collector_id: service.request_params[:survey_collector_id], language: 'en' },
        method: 'post',
        payload: {},
        params: nil
      ).and_return(response)
      service.call
    end
  end

  describe '#upload_image' do
    let(:action) { :upload_image }
    let(:request_params) do
      {
        image_file: 'some-file',
        mime_type: 'image/png',
        filename: 'test.png',
        survey_id: 123,
        image_type: 'question'
      }
    end
    let(:image_data) { 'fake-image-content' }

    before { allow(service).to receive(:request_params).and_return(request_params) }

    it 'uploads image and returns failure when image content is present and response is 400' do
      allow(service).to receive(:get_image_content).with('some-file').and_return(image_data)
      response = double('Response', status: 400, body: { success: 'failure' })
      expect(service).to receive(:make_client_request).with(
        body: {
          file: an_instance_of(Faraday::UploadIO)
        },
        config_endpoint_key: :survey_upload_image,
        payload: {},
        method: 'post',
        placeholder_url_params: {
          surveyId: 123,
          imageType: 'question'
        },
        headers: service.send(:headers),
        params: { update_survey: true },
        multipart: true
      ).and_return(response)
      service.call
    end
  end

  describe '#survey_question_upload_image' do
    let(:action) { :survey_question_upload_image }
    let(:request_params) do
      {
        image_file: 'dummy-file',
        survey_id: 123,
        question_id: 456
      }
    end

    before do
      allow(service).to receive(:request_params).and_return(request_params)
      allow(service).to receive(:payload_with_user_privileges).and_return({})
    end

    it 'returns image_url when response is 200' do
      response = double('Response', status: 200, body: 'example.png')
      expect(service).to receive(:make_client_request).with(
        body: { file: 'dummy-file' },
        config_endpoint_key: :survey_question_upload_image,
        payload: {},
        method: 'post',
        placeholder_url_params: { surveyId: 123, questionId: 456 },
        multipart: true
      ).and_return(response)
      result = service.call
      expect(result).to eq({ image_url: 'example.png' })
    end

    it 'calls render_failure_response when response is not 200' do
      response = double('Response', status: 500, body: 'error')
      allow(service).to receive(:make_client_request).and_return(response)
      expect(service).to receive(:render_failure_response).with(response)
      service.call
    end
  end

  describe '#survey_question_update' do
    let(:action) { :survey_question_update }
    let(:request_params) do
      {
        question: { title: 'Updated title' },
        survey_id: 123,
        question_id: 456
      }
    end

    before do
      allow(service).to receive(:request_params).and_return(request_params)
      allow(service).to receive(:payload_with_user_privileges).and_return({})
    end

    it 'returns success when response is 200' do
      response = double('Response', status: 200)
      expect(service).to receive(:make_client_request).with(
        body: { title: 'Updated title' },
        config_endpoint_key: :survey_question,
        payload: {},
        method: 'put',
        placeholder_url_params: { surveyId: 123, questionId: 456 }
      ).and_return(response)
      result = service.call
      expect(result).to eq({ success: true })
    end

    it 'calls render_failure_response when response is not 200' do
      response = double('Response', status: 400, body: 'invalid')
      allow(service).to receive(:make_client_request).and_return(response)
      expect(service).to receive(:render_failure_response).with(response)
      service.call
    end
  end
end
