# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceServiceApiClient, type: :service, instance_management: true do

  describe '.invoke_api_request' do
    context 'when calling Journey service' do
      let!(:journey_service) do
        InstanceService.find_or_create_by(name: 'Journey') do |service|
          service.host_url = 'www.journeyexample.com'
          service.verified = true
          service.primary_token = 'encrypted_token_123'
        end
      end

      after do
        journey_service.destroy if journey_service.persisted?
      end

      let(:request_params) do
        {
          account_id: 1,
          user_id: 2,
          config_set_id: 123,
          cloned_instance_id: 456,
          workspace_id: 1,
          models: %w[UserConfiguration WorkspaceConfiguration]
        }
      end

      let(:path_key) { :init_clone_configuration_meta }

      let(:expected_url) { 'http://www.journeyexample.com/init-clone/configuration_meta' }

      let(:journey_response) do
        [
          {
            'status' => 'success',
            'message' => 'Clone initiated successfully',
            'data' => {
              'config_set_id' => 123,
              'models_processed' => 2
            }
          }
        ]
      end

      let(:mock_headers) do
        {
          'x-fwi-client-id' => 'freshservice',
          'accept' => 'application/json',
          'X-Request-Id' => nil,
          'X-Forwarded-For' => nil,
          'x-fw-original-domain' => 'test-account.freshservice.com',
          'authorization' => 'Bearer mock_jwt_token'
        }
      end

      let(:mock_typhoeus_response) do
        double('Typhoeus::Response',
          success?: true,
          code: 200,
          body: journey_response.to_json,
          timed_out?: false
        )
      end

      let(:mock_typhoeus_request) do
        double('Typhoeus::Request').tap do |mock|
          allow(mock).to receive(:run).and_return(mock_typhoeus_response)
          allow(mock).to receive(:on_success).and_yield(mock_typhoeus_response)
          allow(mock).to receive(:on_failure)
        end
      end

      before do
        account_mock = double('Account', id: 1, global_workspace_from_cache: double('Workspace', display_id: 1))
        user_mock = double('User', id: 2)
        workspace_mock = double('Workspace', display_id: 1)

        allow(Account).to receive(:current).and_return(account_mock)
        allow(User).to receive(:current).and_return(user_mock)
        allow(Workspace).to receive(:current).and_return(workspace_mock)

        # Mock request headers to avoid JWT authentication
        allow_any_instance_of(JourneyService::Client).to receive(:request_headers).and_return(mock_headers)

        # Mock Typhoeus::Request to avoid actual HTTP calls but allow JourneyService::Request logic to run
        allow(Typhoeus::Request).to receive(:new).and_return(mock_typhoeus_request)

        # Mock JourneyService dependencies
        mock_logger = double('JourneyService::Logger')
        allow(mock_logger).to receive(:log_info)
        allow(JourneyService::Logger).to receive(:new).and_return(mock_logger)

        # Mock JourneyService::Response
        mock_js_response = double('JourneyService::Response',
          data: journey_response,
          code: 200,
          timed_out?: false
        )
        allow(JourneyService::Response).to receive(:new).and_return(mock_js_response)

        # Mock Circuitbox circuit
        mock_circuit = double('Circuit')
        allow(mock_circuit).to receive(:run).and_yield
        allow(Circuitbox).to receive(:circuit).and_return(mock_circuit)

        # Stub CircuitConstants
        stub_const('CircuitConstants', double('CircuitConstants'))
        allow(CircuitConstants).to receive(:get_config).and_return({ journey_service: {} })

        # Mock RequestStore for UUID
        allow(RequestStore).to receive(:store).and_return({ message_uuid: 'test-uuid-123' })

        # Mock the SANDBOX_SDK_CONFIG constant
        allow(Object).to receive(:const_defined?).and_return(true)
        stub_const('SANDBOX_SDK_CONFIG', {
          endpoints: {
            init_clone_configuration_meta: {
              path: '/init-clone/configuration_meta',
              method: :post,
              controller: 'SandboxSdk::SandboxController',
              action: 'init_clone'
            }
          }
        })

        # Mock the service's decrypted_primary_token method
        allow(journey_service).to receive(:decrypted_primary_token).and_return('decrypted_token_123')
      end

      it 'successfully calls the Journey service with correct parameters' do
        result = described_class.invoke_api_request(journey_service, request_params, path_key)

        expect(result).to eq({ code: 200, body: journey_response })
      end

      it 'passes body as JSON when making POST requests to Journey service' do
        expected_headers = mock_headers.merge('content-type' => 'application/json')

        expect(Typhoeus::Request).to receive(:new).with(
          expected_url,
          hash_including(
            method: :post,
            body: request_params.merge(account_id: 1, user_id: 2, workspace_id: 1).to_json,
            headers: expected_headers
          )
        ).and_return(mock_typhoeus_request)

        described_class.invoke_api_request(journey_service, request_params, path_key)
      end

      context 'when Journey service returns an error' do
        let(:error_response) do
          {
            'error_type' => 400,
            'message' => 'Invalid parameters',
            'details' => 'Missing required field: config_set_id'
          }
        end

        let(:error_typhoeus_response) do
          double('Typhoeus::Response',
            success?: false,
            code: 400,
            body: error_response.to_json,
            timed_out?: false
          )
        end

        let(:error_typhoeus_request) do
          double('Typhoeus::Request').tap do |mock|
            allow(mock).to receive(:run).and_return(error_typhoeus_response)
            allow(mock).to receive(:on_success)
            allow(mock).to receive(:on_failure).and_yield(error_typhoeus_response)
          end
        end

        before do
          allow(Typhoeus::Request).to receive(:new).and_return(error_typhoeus_request)

          # Mock error response from JourneyService::Response
          error_js_response = double('JourneyService::Response',
            data: error_response,
            code: 400,
            timed_out?: false
          )
          allow(JourneyService::Response).to receive(:new).and_return(error_js_response)
        end

        it 'returns the error response with the error code' do
          result = described_class.invoke_api_request(journey_service, request_params, path_key)

          expect(result).to eq({ code: 400, body: error_response })
        end
      end
    end
  end
end
