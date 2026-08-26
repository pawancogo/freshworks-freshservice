# frozen_string_literal: true
require_relative '../../spec_helper'

module Csat
  RSpec.describe RiskTokenController, type: :controller, v2_controller: true do
    routes { Csat::Engine.routes }
    include SurveyServHelper

    before(:each) do
      setup
      stub_private_api
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
      @account.enable_itsm_change_risk_survey!
    end

    after(:each) do
      @account.clear_itsm_change_risk_survey!
    end

    describe '#token' do
      it 'returns risk survey token on success' do
        allow(TenantService).to receive(:call)
          .with(action: :create_session, module_type: :risk)
          .and_return({ survey_token: 'risk-token-abc123' })

        get :token, controller_params(workspace_id: @primary_workspace.display_id)

        expect(response).to have_http_status(:ok)
        body = parse_response(response.body)
        expect(body['survey_token']).to eq('risk-token-abc123')
      end

      it 'returns bad_request when token creation fails' do
        allow(TenantService).to receive(:call)
          .with(action: :create_session, module_type: :risk)
          .and_return({ success: false })

        get :token, controller_params(workspace_id: @primary_workspace.display_id)

        expect(response).to have_http_status(:bad_request)
        body = parse_response(response.body)
        expect(body['survey_token']).to be_nil
      end

      it 'returns forbidden when itsm_change_risk_survey feature is disabled' do
        @account.clear_itsm_change_risk_survey!

        get :token, controller_params(workspace_id: @primary_workspace.display_id)

        expect(response).to have_http_status(:forbidden)
      end

      it 'returns forbidden when csat_survey_serv feature is disabled' do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))

        get :token, controller_params(workspace_id: @primary_workspace.display_id)

        expect(response).to have_http_status(:forbidden)
      end

      context 'privilege' do
        it 'returns forbidden for non-admin users' do
          restricted_user = create_dummy_customer
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')

          get :token, controller_params(workspace_id: @primary_workspace.display_id)

          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    describe '#admin_module' do
      it 'returns true' do
        expect(controller.send(:admin_module)).to be(true)
      end
    end
  end
end
