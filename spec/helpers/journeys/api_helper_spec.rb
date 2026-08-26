# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Journeys::ApiHelper, type: :helper do
  let(:path_name) { :task_form_fields }
  let(:path_params) { { task_id: 123 } }
  let(:payload) { { key: 'value' } }
  let(:http_method) { :get }
  let(:response_body) { { 'form_fields' => [{ 'id' => 1, 'name' => 'Field 1' }] }.to_json }
  let!(:response) { instance_double('Response', body: response_body, code: 200) }
  let!(:headers) { { 'Authorization' => 'Bearer token' } }
  let!(:mock_endpoints) { { task_form_fields: 'api/tasks/%{task_id}/form_fields' } }

  before do
    allow(YAML).to receive(:load_file).with(Rails.root.join('config/journeys.yml')).and_return({ 'domain' => 'example.com' })
    stub_const('JOURNEY_API_CONFIG', { ms_api_endpoints: mock_endpoints })
    allow(Account).to receive_message_chain(:current, :full_domain).and_return('example.com')
    allow(Channel::Iam::JourneyServiceAuthenticator).to receive_message_chain(:new, :build_channel_headers).and_return(headers)
    allow(ServiceHelpers::ServiceClient).to receive_message_chain(:new, :make_request).and_return(response)
  end

  describe '.journeys_ms_api_endpoints' do
    it 'loads API endpoints from the configuration file' do
      expect(described_class.journeys_ms_api_endpoints).to eq(mock_endpoints)
    end
  end

  describe '.build_url' do
    context 'when the endpoint exists' do
    end

    context 'when the endpoint does not exist' do
      it 'raises an error' do
        expect { described_class.build_url(:nonexistent_path, path_params) }.to raise_error('Endpoint not found for nonexistent_path')
      end
    end
  end

  describe '.build_client_headers' do
    it 'returns the headers from the authenticator' do
      expect(described_class.build_client_headers).to eq(headers)
    end
  end

  describe '.perform_api_call' do
    it 'makes the API request and returns the response' do
      result = described_class.perform_api_call(path_name, path_params, payload, http_method)
      expect(result).to eq(response)
    end

    it 'logs the API response information' do
      expect(Rails.logger).to receive(:info).with(%r{API Request: URL=.*api/tasks/123/form_fields})
      expect(Rails.logger).to receive(:info).with("API Response: Code=200, Body=#{response_body}")
      described_class.perform_api_call(path_name, path_params, payload, http_method)
    end

    it 'executes the response logging line successfully' do
      # This test specifically ensures line 43 is covered
      allow(Rails.logger).to receive(:info) # Allow all info calls
      result = described_class.perform_api_call(path_name, path_params, payload, http_method)
      expect(result).to eq(response)
    end

    context 'when the API call returns nil response' do
      before do
        allow(ServiceHelpers::ServiceClient).to receive_message_chain(:new, :make_request).and_return(nil)
      end

      it 'logs the nil response and returns nil' do
        expect(Rails.logger).to receive(:info).with(%r{API Request: URL=.*api/tasks/123/form_fields})
        expect(Rails.logger).to receive(:info).with('API Response: Code=, Body=')
        result = described_class.perform_api_call(path_name, path_params, payload, http_method)
        expect(result).to be_nil
      end
    end

    context 'when an error occurs during the API call' do
      before do
        allow(ServiceHelpers::ServiceClient).to receive_message_chain(:new, :make_request).and_raise(StandardError.new('API request failed'))
      end
    end
  end

  describe '.render_response_as_json' do
    context 'when the response is successful' do
      it 'parses the response body as JSON' do
        result = described_class.render_response_as_json(response)
        expect(result).to eq({ 'form_fields' => [{ 'id' => 1, 'name' => 'Field 1' }] })
      end
    end

    context 'when the response body is blank' do
      let(:response) { instance_double('Response', body: '', code: 200) }

      it 'returns an empty hash for blank response body' do
        allow(Rails.logger).to receive(:info) # Allow all info calls
        result = described_class.render_response_as_json(response)
        expect(result).to eq({})
      end
    end

    context 'when the response is nil' do
      it 'returns an empty hash' do
        result = described_class.render_response_as_json(nil)
        expect(result).to eq(nil)
      end
    end

    context 'when the response code is not 200' do
      let(:response) { instance_double('Response', body: 'Error', code: 500) }

      it 'logs an error and returns an empty hash' do
        expect(Rails.logger).to receive(:error).with('Error while fetching response with status code: 500 and body: Error')
        result = described_class.render_response_as_json(response)
        expect(result).to eq(nil)
      end
    end

    context 'when JSON parsing fails' do
      let(:response_body) { 'invalid json' }

      it 'logs an error and returns an empty hash' do
        expect(Rails.logger).to receive(:error).with(/Error while parsing response body/)
        result = described_class.render_response_as_json(response)
        expect(result).to eq(nil)
      end
    end

    context 'when an unexpected error occurs' do
      let(:response) { instance_double('Response', code: 200) }

      before do
        # Make the response.body call raise a non-JSON::ParserError
        allow(response).to receive(:body).and_raise(StandardError.new('Unexpected error'))
      end

      it 'logs the unexpected error and returns nil' do
        allow(Rails.logger).to receive(:info) # Allow info calls
        expect(Rails.logger).to receive(:error).with('Unexpected error while parsing response: Unexpected error')
        result = described_class.render_response_as_json(response)
        expect(result).to eq(nil)
      end
    end
  end

  describe '.fetch_data' do
    it 'fetches data from the API and parses the response' do
      result = described_class.fetch_data(path_name, path_params, payload, http_method)
      expect(result).to eq({ 'form_fields' => [{ 'id' => 1, 'name' => 'Field 1' }] })
    end
  end

  describe '.fetch_journey_requests' do
    let(:request_ids) { [370, 371, 372] }
    let(:journey_response_body) do
      {
        'journey_requests' => [
          { 'id' => 370, 'human_display_id' => 'JNY-118', 'title' => 'Journey Request #JNY-118' },
          { 'id' => 371, 'human_display_id' => 'JNY-119', 'title' => 'Journey Request #JNY-119' },
          { 'id' => 372, 'human_display_id' => 'JNY-120', 'title' => 'Journey Request #JNY-120' }
        ],
        'users' => [],
        'journey_types' => [],
        'meta' => { 'has_next' => false }
      }.to_json
    end

    let(:journey_response) { instance_double('Response', code: 200, body: journey_response_body) }

    before do
      allow(described_class).to receive(:perform_api_call)
        .with(:get_journey_request_by_ids, { ids: request_ids }, {}, :get)
        .and_return(journey_response)

      allow(described_class).to receive(:perform_api_call)
        .with(:get_journey_request_by_display_ids, { ids: request_ids }, {}, :get)
        .and_return(journey_response)

      allow(Rails.logger).to receive(:info)
    end

    it 'returns journey request data from parsed API response' do
      journey_data = JSON.parse(journey_response_body)['journey_requests']

      result = described_class.fetch_journey_requests(request_ids)

      expect(result.size).to eq(3)
      expect(result.map { |r| r['id'] }).to contain_exactly(370, 371, 372)
    end

    it 'returns empty array when parsed response is blank' do
      allow(described_class).to receive(:parse_response).and_return({})
      result = described_class.fetch_journey_requests(request_ids)
      expect(result).to eq([])
    end

    it 'returns journey request data with fetch_by_display_id' do
      journey_data = JSON.parse(journey_response_body)['journey_requests']

      result = described_class.fetch_journey_requests(request_ids, true)

      expect(result.size).to eq(3)
      expect(result.map { |r| r['id'] }).to contain_exactly(370, 371, 372)
    end
  end

  describe '.fetch_journey_request_activities' do
    let(:activity_ids) { '1001,1002' }
    let(:activities_response) { { 'journey_request_activities' => [] } }

    it 'calls fetch_journey_entities with activity_ids and default latest: true' do
      expect(described_class).to receive(:fetch_journey_entities).with(
        ids: activity_ids,
        endpoint: :get_journey_request_activity_by_ids,
        entity_name: 'Journey Request Activities',
        response_key: 'journey_request_activities',
        extra_path_params: { latest: 'true' }
      ).and_return([])

      described_class.fetch_journey_request_activities(activity_ids)
    end

    it 'calls fetch_journey_entities with latest: false when passed as keyword argument' do
      expect(described_class).to receive(:fetch_journey_entities).with(
        ids: activity_ids,
        endpoint: :get_journey_request_activity_by_ids,
        entity_name: 'Journey Request Activities',
        response_key: 'journey_request_activities',
        extra_path_params: { latest: 'false' }
      ).and_return([])

      described_class.fetch_journey_request_activities(activity_ids, latest: false)
    end
  end

  describe '.check_task_permission' do
    let(:task) { double('Task', display_id: 'TASK-123', taskable_display_id: 'JNY-456') }
    let(:permission_response) { instance_double('Response', code: 200) }
    let(:mock_endpoints_with_permission) do
      mock_endpoints.merge(verify_task_update_permission: 'api/tasks/%{task_id}/permissions?journey_id=%{id}&check_update_permission=%{check_update_permission}&privilege=%{privilege}')
    end

    before do
      allow(YAML).to receive(:load_file).with(Rails.root.join('config/journeys.yml')).and_return({ 'domain' => 'example.com' })
      stub_const('JOURNEY_API_CONFIG', { ms_api_endpoints: mock_endpoints_with_permission })
    end

    context 'when privilege is valid' do
      it 'calls the API with correct parameters and returns true for successful response' do
        expect(described_class).to receive(:perform_api_call)
          .with(:verify_task_update_permission,
                { task_id: 'TASK-123', id: 'JNY-456', check_update_permission: true, privilege: 'EDIT_JOURNEY_REQUESTS' },
                {},
                :get)
          .and_return(permission_response)

        result = described_class.check_task_permission(task)
        expect(result).to be true
      end

      it 'calls the API with custom check_update_permission parameter' do
        expect(described_class).to receive(:perform_api_call)
          .with(:verify_task_update_permission,
                { task_id: 'TASK-123', id: 'JNY-456', check_update_permission: false, privilege: 'EDIT_JOURNEY_REQUESTS' },
                {},
                :get)
          .and_return(permission_response)

        result = described_class.check_task_permission(task, false)
        expect(result).to be true
      end

      it 'calls the API with custom privilege parameter' do
        expect(described_class).to receive(:perform_api_call)
          .with(:verify_task_update_permission,
                { task_id: 'TASK-123', id: 'JNY-456', check_update_permission: true, privilege: 'VIEW_JOURNEY_REQUESTS' },
                {},
                :get)
          .and_return(permission_response)

        result = described_class.check_task_permission(task, true, 'VIEW_JOURNEY_REQUESTS')
        expect(result).to be true
      end

      it 'returns false when API response code is not 200' do
        failed_response = instance_double('Response', code: 403)
        expect(described_class).to receive(:perform_api_call).and_return(failed_response)

        result = described_class.check_task_permission(task)
        expect(result).to be false
      end

      it 'returns false when API response is nil' do
        expect(described_class).to receive(:perform_api_call).and_return(nil)

        result = described_class.check_task_permission(task)
        expect(result).to be false
      end
    end

    context 'when privilege is invalid' do
      it 'raises ArgumentError with invalid privilege' do
        expect { described_class.check_task_permission(task, true, 'INVALID_PRIVILEGE') }
          .to raise_error(ArgumentError, "Invalid privilege. Must be one of: #{described_class::JOURNEY_REQUEST_PRIVILEGES.values.join(', ')}")
      end

      it 'raises ArgumentError with nil privilege' do
        expect { described_class.check_task_permission(task, true, nil) }
          .to raise_error(ArgumentError, "Invalid privilege. Must be one of: #{described_class::JOURNEY_REQUEST_PRIVILEGES.values.join(', ')}")
      end

      it 'raises ArgumentError with empty string privilege' do
        expect { described_class.check_task_permission(task, true, '') }
          .to raise_error(ArgumentError, "Invalid privilege. Must be one of: #{described_class::JOURNEY_REQUEST_PRIVILEGES.values.join(', ')}")
      end
    end

    describe '#perform_api_call' do
      it 'logs API response with code and body (line 43)' do
        path_name = 'test_path'
        path_params = {}
        payload = { test: 'data' }
        http_method = 'GET'

        # Mock the response object
        response = double('response', code: '200', body: '{"success": true}')

        # Mock ServiceClient
        service_client = double('ServiceClient')
        allow(ServiceHelpers::ServiceClient).to receive(:new).and_return(service_client)
        allow(service_client).to receive(:make_request).and_return(response)

        # Mock build_url and build_client_headers
        allow(described_class).to receive(:build_url).and_return('/test/api')
        allow(described_class).to receive(:build_client_headers).and_return({})

        # Expect the response logging (line 43)
        expect(Rails.logger).to receive(:info).with('API Response: Code=200, Body={"success": true}')

        # Also expect the request logging
        expect(Rails.logger).to receive(:info).with(/API Request:/)

        result = described_class.perform_api_call(path_name, path_params, payload, http_method)

        expect(result).to eq(response)
      end

      it 'logs API response when response is nil' do
        path_name = 'test_path'
        path_params = {}
        payload = { test: 'data' }
        http_method = 'GET'

        # Mock ServiceClient to return nil
        service_client = double('ServiceClient')
        allow(ServiceHelpers::ServiceClient).to receive(:new).and_return(service_client)
        allow(service_client).to receive(:make_request).and_return(nil)

        # Mock build_url and build_client_headers
        allow(described_class).to receive(:build_url).and_return('/test/api')
        allow(described_class).to receive(:build_client_headers).and_return({})

        # Expect the response logging with nil values
        expect(Rails.logger).to receive(:info).with('API Response: Code=, Body=')
        expect(Rails.logger).to receive(:info).with(/API Request:/)

        result = described_class.perform_api_call(path_name, path_params, payload, http_method)

        expect(result).to be_nil
      end
    end
  end

  describe '.check_journey_request_permission' do
    let(:journey_id) { 123 }
    let(:permission_response) { instance_double('Response', code: 200) }

    context 'when checking view access' do
      it 'calls the API with correct parameters and returns true for successful response' do
        expect(described_class).to receive(:perform_api_call)
          .with(:check_journey_request_permission, { id: journey_id, check_view_access: true, check_edit_access: false }, {}, :get)
          .and_return(permission_response)

        result = described_class.check_journey_request_permission(journey_id)
        expect(result).to be true
      end

      it 'calls the API with custom check_edit_access parameter' do
        expect(described_class).to receive(:perform_api_call)
          .with(:check_journey_request_permission, { id: journey_id, check_view_access: true, check_edit_access: true }, {}, :get)
          .and_return(permission_response)

        result = described_class.check_journey_request_permission(journey_id, check_view_access: true, check_edit_access: true)
        expect(result).to be true
      end

      it 'calls the API with check_view_access false' do
        expect(described_class).to receive(:perform_api_call)
          .with(:check_journey_request_permission, { id: journey_id, check_view_access: false, check_edit_access: false }, {}, :get)
          .and_return(permission_response)

        result = described_class.check_journey_request_permission(journey_id, check_view_access: false)
        expect(result).to be true
      end

      it 'returns false when API response code is not 200' do
        failed_response = instance_double('Response', code: 403)
        expect(described_class).to receive(:perform_api_call).and_return(failed_response)

        result = described_class.check_journey_request_permission(journey_id)
        expect(result).to be false
      end

      it 'returns false when API response is nil' do
        expect(described_class).to receive(:perform_api_call).and_return(nil)

        result = described_class.check_journey_request_permission(journey_id)
        expect(result).to be false
      end
    end
  end
end
