# frozen_string_literal: true
require 'rspec'
require 'spec_helper'

RSpec.describe AnalyticReportsController, type: :controller, v2_controller: true do

  before(:each) do
    setup
    stub_private_api
    request.headers['Accept'] = 'application/json'
  end
  describe '#platform_token' do
    context 'when user has freddy_insights privilege' do
      it 'returns the auth' do
        @agent.make_current
        allow_any_instance_of(AnalyticReportsController).to receive(:api_current_user).and_return(@agent)
        allow_any_instance_of(::Account).to receive(:freddy_insights_feature?).and_return(true)
        allow(Analytics::PlatformToken).to receive(:auth).and_return('jwt-token')
        get :platform_token
        expect(JSON.parse(response.body).symbolize_keys).to eq(token: 'jwt-token')
      end
    end
    context 'when user does not have freddy_insights privilege' do
      it 'returns forbidden' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        allow_any_instance_of(AnalyticReportsController).to receive(:api_current_user).and_return(@agent)
        allow(@agent).to receive(:privilege?).with(:freddy_insights, anything, anything).and_return(false)
        allow(@agent).to receive(:privilege?).with(:ai_freddy_insights, nil, {:options=>{:account_level_access=>false, :workspace_id=>nil}}).and_return(false)
        get :platform_token
        expect(response).to have_http_status(:forbidden)
      end
    end
  end
  describe '#export' do
    context 'when the export uuid is valid' do
      it 'returns the auth' do
        re_response = { 'response' => '/aws' }
        allow(HTTParty).to receive(:get).and_return(re_response)
        allow(re_response).to receive(:success?).and_return(true)
        get :export, params: { id: '47ef4de4-d151-4db0-a719-ed8b4dea0a65' }
        expect(response).to redirect_to('/aws')
      end
    end
    context 'when the export uuid is valid' do
      it 'returns not found' do
        @agent.make_current
        get :export, params: { id: '/login' }
        expect(response).to have_http_status(:bad_request)
      end
    end
  end

  # Test cases for lib/integrations/freshrelease/api.rb#get_pm_analytics_export_data
  describe '#export_fr' do
    it 'calls freshrelease api to get analytics export data' do
      export_id = '47ef4de4-d151-4db0-a719-ed8b4dea0a65'
      export_url = 'https://example.com/export-data.csv'
      domain = 'test.freshrelease.com'

      stub_request(:get, "https://#{domain}/fw_api/reports/export?id=#{export_id}")
        .to_return(status: 200, body: { success: true, response: export_url }.to_json, headers: {})

      allow(@account).to receive(:fr_app).and_return('enabled')
      allow(@account).to receive(:freshrelease_domain).and_return(domain)
      allow(Account).to receive(:current).and_return(@account)

      freshrelease_app_data = double('freshrelease_app_data')
      configs = double('configs')
      inputs = double('inputs')
      allow(@account).to receive(:freshrelease_app_data).and_return(freshrelease_app_data)
      allow(freshrelease_app_data).to receive(:configs).and_return(configs)
      allow(configs).to receive(:[]).with(:inputs).and_return(inputs)
      allow(inputs).to receive(:[]).with(:domain).and_return(domain)

      get :export_fr, params: { id: export_id }

      expect(response).to redirect_to(export_url)
      expect(response).to have_http_status(:found)
      expect(WebMock).to have_requested(:get, "https://#{domain}/fw_api/reports/export?id=#{export_id}")
    end
  end
end
