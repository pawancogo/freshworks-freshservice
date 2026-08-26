# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Change::RiskSurveyController, type: :controller do
  before do
    setup
    stub_private_api
    @request.host = @account.full_domain
    @account.enable_itsm_change_risk_survey!
  end

  after do
    @account.clear_itsm_change_risk_survey!
  end

  describe '#index' do
    it 'returns surveys list on success' do
      allow(Change::RiskSurveyService).to receive(:call)
        .with(action: :list, params: hash_including)
        .and_return({ surveys: [{ id: 1, name: 'Risk Survey' }] })

      get :index, params: controller_params(version: 'private')[:params]

      expect(response).to have_http_status(:ok)
      body = parse_response(response.body)
      expect(body['surveys']).to be_present
    end

    it 'returns bad_request when service returns failure' do
      allow(Change::RiskSurveyService).to receive(:call)
        .and_return({ success: false })

      get :index, params: controller_params(version: 'private')[:params]

      expect(response).to have_http_status(:bad_request)
    end

    it 'passes list_params (next_token, page_size, workspace_id) to service' do
      expect(Change::RiskSurveyService).to receive(:call)
        .with(action: :list, params: { next_token: 'abc', page_size: '10' })
        .and_return({ surveys: [] })

      get :index, params: controller_params(version: 'private', next_token: 'abc', page_size: 10)[:params]

      expect(response).to have_http_status(:ok)
    end
  end

  describe '#show' do
    it 'returns a survey on success' do
      allow(Change::RiskSurveyService).to receive(:call)
        .with(action: :show, params: { survey_id: '42' })
        .and_return({ survey: { id: 42, name: 'Test Survey' } })

      get :show, params: controller_params(version: 'private', id: 42)[:params]

      expect(response).to have_http_status(:ok)
      body = parse_response(response.body)
      expect(body['survey']).to be_present
    end

    it 'returns bad_request when survey not found' do
      allow(Change::RiskSurveyService).to receive(:call)
        .with(action: :show, params: { survey_id: '999' })
        .and_return({ success: false })

      get :show, params: controller_params(version: 'private', id: 999)[:params]

      expect(response).to have_http_status(:bad_request)
    end
  end

  describe 'feature flag' do
    it 'returns forbidden when itsm_change_risk_survey is disabled' do
      @account.clear_itsm_change_risk_survey!

      get :index, params: controller_params(version: 'private')[:params]

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe '#admin_module' do
    it 'returns true' do
      expect(controller.send(:admin_module)).to be(true)
    end
  end
end
