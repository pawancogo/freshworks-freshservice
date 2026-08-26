# frozen_string_literal: true

require 'spec_helper'

module Admin
  RSpec.describe DataUsageController, type: :controller, v2_controller: true do
    include ControllerTestHelper
    include AgentHelper
    include AccountHelper

    before do
      setup
      stub_private_api
      login_as(@agent)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(
        @agent.single_access_token, 'X'
      )
      @account.make_current
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:allowed_to_access?).and_return(true)
    end

    describe '#show' do
      context 'when app_data_usage is disabled' do
        before do
          allow(@account).to receive_message_chain(:account_additional_settings_from_cache, :flags).and_return({})
          allow(controller).to receive(:current_user).and_return(@agent)
          allow(@agent).to receive(:privilege?).and_return(true)
        end

        it 'returns forbidden' do
          get :show, params: controller_params[:params]
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when user lacks admin_tasks privilege' do
        before do
          allow(@account).to receive_message_chain(:account_additional_settings_from_cache, :flags).and_return({'app_data_usage' => true})
          allow(controller).to receive(:allowed_to_access?).and_return(false)
        end

        it 'returns forbidden' do
          get :show, params: controller_params[:params]
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when user has admin_tasks privilege' do
        let(:analytics_double) do
          instance_double(
            Admin::DataUsageAnalytics,
            iframe_url: 'http://fv.test/?auth=stub&appName=stub',
            expires_at: '2030-01-01T00:00:00Z'
          )
        end

        before do
          allow(@account).to receive_message_chain(:account_additional_settings_from_cache, :flags).and_return({'app_data_usage' => true})
          allow(controller).to receive(:current_user).and_return(@agent)
          allow(@agent).to receive(:privilege?).and_return(true)
          allow(Admin::DataUsageAnalytics).to receive(:new).and_return(analytics_double)
        end

        it 'returns embed metadata' do
          get :show, params: controller_params[:params]
          expect(response).to have_http_status(:ok)
          body = JSON.parse(response.body)
          expect(body['iframe_url']).to eq('http://fv.test/?auth=stub&appName=stub')
          expect(body['expires_at']).to eq('2030-01-01T00:00:00Z')
          expect(body['contract_version']).to eq(Admin::DataUsageAnalytics::CONTRACT_VERSION)
        end

        it 'builds analytics and renders payload with status ok' do
          expect(Admin::DataUsageAnalytics).to receive(:new).and_return(analytics_double)
          expect(controller).to receive(:render_data).with(
            hash_including(
              iframe_url: 'http://fv.test/?auth=stub&appName=stub',
              expires_at: '2030-01-01T00:00:00Z',
              contract_version: Admin::DataUsageAnalytics::CONTRACT_VERSION
            ),
            status: :ok
          )

          get :show, params: controller_params[:params]
        end

        it 'executes show action body and calls render_data' do
          expect(Admin::DataUsageAnalytics).to receive(:new).and_return(analytics_double)
          expect(controller).to receive(:render_data)
          controller.send(:show)
        end
      end
    end
  end
end
