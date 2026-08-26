# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('api/app/controllers/api_integrations/marketplace_app_helpers_controller.rb')

RSpec.describe ApiIntegrations::MarketplaceAppHelpersController, type: :controller, v2_controller: true do
  include UsersHelper
  include ControllerTestHelper
  routes { Rails.application.routes }
  setup :activate_authlogic

  describe 'POST #seed_data' do
    before do
      @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Account Admin')&.id})
      login_as(@agent)
      allow(SidekiqWorker).to receive(:enqueue).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(true)
    end

    context 'when the app is supported' do
      let(:supported_app) { 'amazon_connect' }
      it 'enqueues the correct worker' do
        Sidekiq::Testing.fake! do
          post :seed_data, params: { app_name: supported_app }, as: :json
          expect(response).to have_http_status(:ok)
        end
      end
    end

    context 'when the app is not supported' do
      it 'returns a 404 Not Found' do
        post :seed_data, params: { app_name: 'unsupported_app' }, as: :json
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'POST #notify_via_email' do
    before do
      @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Account Admin')&.id})
      login_as(@agent)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(true)
    end

    it 'returns 200 and mailer job is enqueued' do
      expect(Marketplace::MarketplaceAppMailer).to receive(:send_with_sidekiq).with(
        :send_marketplace_app_email,
        hash_including(
          to: 'test@example.com',
          to_role: 'account_admins',
          subject: 'Test Subject',
          body: '<p>Test Body</p>',
          app_name: 'sharepoint_document'
        )
      ).and_return(true)
      request.headers['APP-NAME'] = 'sharepoint_document'
      post :notify_via_email, params: { to: 'test@example.com', to_role: 'account_admins', subject: 'Test Subject', body: '<p>Test Body</p>' }, as: :json
      expect(response).to have_http_status(:ok)
    end

    it 'returns a 400 if app name is not provided' do
      post :notify_via_email, params: { to: 'test@example.com', to_role: 'account_admins', subject: 'Test Subject', body: '<p>Test Body</p>' }, as: :json
      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include('app_not_found')
    end
  end

  describe 'GET #account_info' do
    before do
      @agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Account Admin')&.id})
      login_as(@agent)
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(true)
    end

    it 'returns 200 with account id' do
      request.headers['APP-NAME'] = 'amazon_connect'
      get :account_info, as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['account_id']).to eq(@account.id)
    end

    it 'returns account_id in the response data' do
      request.headers['APP-NAME'] = 'zoom_phone'
      get :account_info, as: :json
      expect(response.parsed_body['account_id']).to eq(@account.id)
    end

    it 'returns a 400 error with app_not_found message' do
      get :account_info, as: :json
      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include('app_not_found')
    end
  end
end
