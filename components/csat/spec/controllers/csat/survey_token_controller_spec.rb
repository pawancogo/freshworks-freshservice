# frozen_string_literal: true
require_relative '../../spec_helper'

module Csat
  RSpec.describe SurveyTokenController, type: :controller, v2_controller: true do
    routes { Csat::Engine.routes }
    include SurveyServHelper

    before(:each) do
      setup
      stub_private_api
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
    end

    describe '# token' do
      it 'should return csat token' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201, body: { 'session_id': SecureRandom.hex(16) }))
        get :token, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['survey_token']).to be_present
      end

      it 'should return csat token only for global workspace' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201, body: { 'session_id': SecureRandom.hex(16) }))
        get :token, controller_params({ workspace_id: @account.global_workspace_from_cache.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['survey_token']).to be_present
        expect(decode_jwt_token(actual_response['survey_token'])[0]['workspaces'].keys).to be_eql(["#{@account.global_workspace_from_cache.display_id}"])
      end

      it 'should return csat token - freddy feature is enabled' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201, body: { 'session_id': SecureRandom.hex(16) }))
        allow_any_instance_of(Account).to(receive(:survey_assist_enabled?).and_return(true))
        allow_any_instance_of(Account).to(receive(:freddy_copilot_addon?).and_return(true))
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        get :token, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['survey_token']).to be_present
        expect(decode_jwt_token(actual_response['survey_token'])[0]['freddy_enabled_features']).to eq(['all'].to_json)
      end

      it 'does not return CSAT token when Freddy feature is not enabled' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201, body: { 'session_id': SecureRandom.hex(16) }))
        allow_any_instance_of(Account).to receive(:survey_assist_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        get :token, params: { workspace_id: @primary_workspace.display_id }, format: :json
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        token_payload = decode_jwt_token(actual_response['survey_token'])[0]
        expect(token_payload['freddy_enabled_features']).to be_nil
      end

      it 'does not return CSAT token when user lacks privilege' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 201, body: { 'session_id': SecureRandom.hex(16) }))
        allow_any_instance_of(Account).to receive(:survey_assist_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        get :token, params: { workspace_id: @primary_workspace.display_id }, format: :json
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        token_payload = decode_jwt_token(actual_response['survey_token'])[0]
        expect(token_payload['freddy_enabled_features']).to be_nil
      end

      it 'should not return csat token' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 400, body: {}))
        get :token, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['success']).to be_falsey
      end

      it 'should not return csat token - when flag is not enabled' do
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
        get :token, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(403)
      end

      context 'privilege' do
        it 'should not return csat token' do
          restricted_user = create_dummy_customer
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          get :token, controller_params({ workspace_id: @primary_workspace.display_id })
          expect(response).to have_http_status(403)
        end
      end
    end

    describe '# freshsurvey tenant account' do
      it 'cleanup verify' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return('')
        mock_response = Faraday::Response.new(status: 200, body: {})
        allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
        @temp = @account
        Account.reset_current
        create_test_account('survey-freshid', +"survey-Test-Account#{Time.now.to_i}")
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          destroy_account(@account)
          job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |i| i['class'].eql?(Csat::TenantWorker.to_s) }
          expect(job).to be_present
        end
      ensure
        @account = @temp
        @account.make_current
      end

      it 'cleanup verify - when flag is not enabled' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return('')
        mock_response = Faraday::Response.new(status: 200, body: {})
        allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
        allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
        @temp = @account
        Account.reset_current
        create_test_account('survey-freshid', +"survey-Test-Account#{Time.now.to_i}")
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          destroy_account(@account)
          job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |i| i['class'].eql?(Csat::TenantWorker.to_s) }
          expect(job).to be_nil
        end
      ensure
        @account = @temp
        @account.make_current
      end
    end

    it 'should call Csat.engine_url_for' do
      expect(controller).to receive_message_chain(:csat_engine, :url_for).with(only_path: false)
      controller.send(:engine_url_for)
    end
  end
end
