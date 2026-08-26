# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TaskManagement::Service, type: :service do
  let(:workspace_id) { Workspace.primary_workspace_display_id }
  let(:checklist_template_mappings) { [{ checklist_template_id: 1, checklistable_type: 'catalog_item', checklistable_id: 456 }] }
  let(:valid_params) do
    {
      workspace_id: workspace_id,
      checklist_template_mappings: checklist_template_mappings
    }
  end

  describe '#initialize' do
    it 'sets action as symbol' do
      service = described_class.new(action: 'checklist_template_mappings', **valid_params)
      expect(service.action).to eq(:checklist_template_mappings)
    end

    it 'sets params hash' do
      service = described_class.new(action: :checklist_template_mappings, **valid_params)
      expect(service.params).to eq(valid_params)
    end

    it 'initializes response as nil' do
      service = described_class.new(action: :checklist_template_mappings, **valid_params)
      expect(service.response).to be_nil
    end

    it 'initializes result as nil' do
      service = described_class.new(action: :checklist_template_mappings, **valid_params)
      expect(service.result).to be_nil
    end
  end

  describe '#call' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:mock_response) { double('response', status: 200, body: { 'success' => true }) }

    before do
      allow(service).to receive(:validate_inputs)
      allow(service).to receive(:make_api_call).and_return(mock_response)
      allow(service).to receive(:handle_response)
    end

    it 'calls validate_inputs' do
      expect(service).to receive(:validate_inputs)
      service.call
    end

    it 'calls make_api_call and assigns response' do
      expect(service).to receive(:make_api_call).and_return(mock_response)
      service.call
      expect(service.response).to eq(mock_response)
    end

    it 'calls handle_response with the response' do
      allow(service).to receive(:make_api_call).and_return(mock_response)
      expect(service).to receive(:handle_response)
      service.call
    end

    context 'when exception occurs' do
      let(:error) { StandardError.new('Test error') }

      before do
        allow(service).to receive(:make_api_call).and_raise(error)
        allow(service).to receive(:handle_exception)
      end

      it 'calls handle_exception' do
        expect(service).to receive(:handle_exception).with(error)
        service.call
      end
    end

    it 'returns self' do
      result = service.call
      expect(result).to eq(service)
    end
  end

  describe '#success?' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when result has success: true' do
      before do
        service.instance_variable_set(:@result, { success: true })
      end

      it 'returns true' do
        expect(service.success?).to be true
      end
    end

    context 'when result has success: false' do
      before do
        service.instance_variable_set(:@result, { success: false })
      end

      it 'returns false' do
        expect(service.success?).to be false
      end
    end

    context 'when result is nil' do
      it 'returns false' do
        expect(service.success?).to be false
      end
    end
  end

  describe '#error?' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when success? returns true' do
      before do
        allow(service).to receive(:success?).and_return(true)
      end

      it 'returns false' do
        expect(service.error?).to be false
      end
    end

    context 'when success? returns false' do
      before do
        allow(service).to receive(:success?).and_return(false)
      end

      it 'returns true' do
        expect(service.error?).to be true
      end
    end
  end

  describe '#error_message' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when result has error_message' do
      before do
        service.instance_variable_set(:@result, { error_message: 'Test error' })
      end

      it 'returns error message' do
        expect(service.error_message).to eq('Test error')
      end
    end

    context 'when result is nil' do
      it 'returns nil' do
        expect(service.error_message).to be_nil
      end
    end
  end

  describe '#data' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when result has data' do
      let(:data_hash) { { 'key' => 'value' } }

      before do
        service.instance_variable_set(:@result, { data: data_hash })
      end

      it 'returns data' do
        expect(service.data).to eq(data_hash)
      end
    end

    context 'when result is nil' do
      it 'returns nil' do
        expect(service.data).to be_nil
      end
    end
  end

  describe '#status' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when result has status' do
      before do
        service.instance_variable_set(:@result, { status: 201 })
      end

      it 'returns status from result' do
        expect(service.status).to eq(201)
      end
    end

    context 'when result has no status but response has status' do
      let(:mock_response) { double('response', status: 200) }

      before do
        service.instance_variable_set(:@result, {})
        service.instance_variable_set(:@response, mock_response)
      end

      it 'returns status from response' do
        expect(service.status).to eq(200)
      end
    end

    context 'when both result and response are nil' do
      it 'returns nil' do
        expect(service.status).to be_nil
      end
    end
  end

  describe '#validate_inputs' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when action is checklist_template_mappings' do
      it 'calls validate_checklist_template_mappings_params' do
        expect(service).to receive(:validate_checklist_template_mappings_params)
        service.send(:validate_inputs)
      end
    end

    context 'when action is fetch_checklist_template_mappings' do
      let(:fetch_params) do
        {
          workspace_id: workspace_id,
          checklistable_type: 'catalog_item',
          checklistable_id: 123
        }
      end
      let(:service) { described_class.new(action: :fetch_checklist_template_mappings, **fetch_params) }

      it 'calls validate_fetch_checklist_template_mappings_params' do
        expect(service).to receive(:validate_fetch_checklist_template_mappings_params)
        service.send(:validate_inputs)
      end
    end

    context 'when action is unknown' do
      let(:service) { described_class.new(action: :unknown_action, **valid_params) }

      it 'does not raise error' do
        expect { service.send(:validate_inputs) }.not_to raise_error
      end
    end
  end

  describe '#validate_checklist_template_mappings_params' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when checklist_template_mappings is blank' do
      let(:invalid_params) { valid_params.merge(checklist_template_mappings: nil) }
      let(:service) { described_class.new(action: :checklist_template_mappings, **invalid_params) }

      it 'raises ArgumentError' do
        expect { service.send(:validate_checklist_template_mappings_params) }
          .to raise_error(ArgumentError, 'checklist_template_mappings cannot be blank')
      end
    end

    context 'when workspace_id is blank' do
      let(:invalid_params) { valid_params.merge(workspace_id: nil) }
      let(:service) { described_class.new(action: :checklist_template_mappings, **invalid_params) }

      it 'raises ArgumentError' do
        expect { service.send(:validate_checklist_template_mappings_params) }
          .to raise_error(ArgumentError, 'workspace_id cannot be blank')
      end
    end

    context 'when both params are valid' do
      it 'does not raise error' do
        expect { service.send(:validate_checklist_template_mappings_params) }.not_to raise_error
      end
    end
  end

  describe '#make_api_call' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when action is checklist_template_mappings' do
      it 'calls call_checklist_template_mappings' do
        expect(service).to receive(:call_checklist_template_mappings)
        service.send(:make_api_call)
      end
    end

    context 'when action is fetch_checklist_template_mappings' do
      let(:fetch_params) do
        {
          workspace_id: workspace_id,
          checklistable_type: 'catalog_item',
          checklistable_id: 123
        }
      end
      let(:service) { described_class.new(action: :fetch_checklist_template_mappings, **fetch_params) }

      it 'calls call_fetch_checklist_template_mappings' do
        expect(service).to receive(:call_fetch_checklist_template_mappings)
        service.send(:make_api_call)
      end
    end

    context 'when action is unknown' do
      let(:service) { described_class.new(action: :unknown_action, **valid_params) }

      it 'raises ArgumentError' do
        expect { service.send(:make_api_call) }
          .to raise_error(ArgumentError, 'Unknown action: unknown_action')
      end
    end
  end

  describe '#call_checklist_template_mappings' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:mock_response) { double('response', status: 200, body: {}) }

    before do
      allow(TaskService::Proxy).to receive(:call_api).and_return(mock_response)
    end

    it 'extracts workspace_id from params' do
      expect(service.send(:call_checklist_template_mappings)).to eq(mock_response)
    end

    it 'extracts checklist_template_mappings from params' do
      service.send(:call_checklist_template_mappings)
      expect(TaskService::Proxy).to have_received(:call_api)
    end

    it 'builds request body with checklist_template_mappings' do
      service.send(:call_checklist_template_mappings)
      expect(TaskService::Proxy).to have_received(:call_api) do |args|
        expect(args[:body][:checklist_template_mappings]).to eq(checklist_template_mappings)
      end
    end

    it 'builds endpoint path with workspace_id' do
      service.send(:call_checklist_template_mappings)
      expect(TaskService::Proxy).to have_received(:call_api) do |args|
        expect(args[:endpoint]).to eq("task-management/ws/#{workspace_id}/checklist-template-mappings")
      end
    end

    it 'calls TaskService::Proxy.call_api with correct parameters' do
      service.send(:call_checklist_template_mappings)
      expect(TaskService::Proxy).to have_received(:call_api).with(
        endpoint: "task-management/ws/#{workspace_id}/checklist-template-mappings",
        body: { checklist_template_mappings: checklist_template_mappings },
        request_method: :post,
        jwt_context: :iam
      )
    end

    it 'returns the response from proxy' do
      result = service.send(:call_checklist_template_mappings)
      expect(result).to eq(mock_response)
    end
  end

  describe '#validate_fetch_checklist_template_mappings_params' do
    let(:fetch_params) do
      {
        workspace_id: workspace_id,
        checklistable_type: 'catalog_item',
        checklistable_id: 123
      }
    end
    let(:service) { described_class.new(action: :fetch_checklist_template_mappings, **fetch_params) }

    context 'when workspace_id is blank' do
      let(:invalid_params) { fetch_params.merge(workspace_id: nil) }
      let(:service) { described_class.new(action: :fetch_checklist_template_mappings, **invalid_params) }

      it 'raises ArgumentError' do
        expect { service.send(:validate_fetch_checklist_template_mappings_params) }
          .to raise_error(ArgumentError, 'workspace_id cannot be blank')
      end
    end

    context 'when checklistable_type is blank' do
      let(:invalid_params) { fetch_params.merge(checklistable_type: nil) }
      let(:service) { described_class.new(action: :fetch_checklist_template_mappings, **invalid_params) }

      it 'raises ArgumentError' do
        expect { service.send(:validate_fetch_checklist_template_mappings_params) }
          .to raise_error(ArgumentError, 'checklistable_type cannot be blank')
      end
    end

    context 'when checklistable_id is blank' do
      let(:invalid_params) { fetch_params.merge(checklistable_id: nil) }
      let(:service) { described_class.new(action: :fetch_checklist_template_mappings, **invalid_params) }

      it 'raises ArgumentError' do
        expect { service.send(:validate_fetch_checklist_template_mappings_params) }
          .to raise_error(ArgumentError, 'checklistable_id cannot be blank')
      end
    end

    context 'when all params are valid' do
      it 'does not raise error' do
        expect { service.send(:validate_fetch_checklist_template_mappings_params) }.not_to raise_error
      end
    end
  end

  describe '#call_fetch_checklist_template_mappings' do
    let(:fetch_params) do
      {
        workspace_id: workspace_id,
        checklistable_type: 'catalog_item',
        checklistable_id: 123
      }
    end
    let(:service) { described_class.new(action: :fetch_checklist_template_mappings, **fetch_params) }
    let(:mock_response) { double('response', status: 200, body: {}) }

    before do
      allow(TaskService::Proxy).to receive(:call_api).and_return(mock_response)
    end

    it 'extracts workspace_id from params' do
      service.send(:call_fetch_checklist_template_mappings)
      expect(TaskService::Proxy).to have_received(:call_api) do |args|
        expect(args[:endpoint]).to include("ws/#{workspace_id}")
      end
    end

    it 'builds endpoint path with workspace_id' do
      service.send(:call_fetch_checklist_template_mappings)
      expect(TaskService::Proxy).to have_received(:call_api) do |args|
        expect(args[:endpoint]).to eq("task-management/ws/#{workspace_id}/checklist-template-mappings")
      end
    end

    it 'builds query params with checklistable_type and checklistable_id' do
      service.send(:call_fetch_checklist_template_mappings)
      expect(TaskService::Proxy).to have_received(:call_api) do |args|
        expect(args[:params][:checklistable_type]).to eq('catalog_item')
        expect(args[:params][:checklistable_id]).to eq(123)
      end
    end

    it 'calls TaskService::Proxy.call_api with correct parameters' do
      service.send(:call_fetch_checklist_template_mappings)
      expect(TaskService::Proxy).to have_received(:call_api).with(
        endpoint: "task-management/ws/#{workspace_id}/checklist-template-mappings",
        params: {
          checklistable_type: 'catalog_item',
          checklistable_id: 123
        },
        request_method: :get,
        jwt_context: :service
      )
    end

    it 'passes include query param when provided' do
      svc = described_class.new(
        action: :fetch_checklist_template_mappings,
        workspace_id: workspace_id,
        checklistable_type: 'catalog_item',
        checklistable_id: 123,
        include: 'checklist_template'
      )
      svc.send(:call_fetch_checklist_template_mappings)
      expect(TaskService::Proxy).to have_received(:call_api).with(
        hash_including(
          params: hash_including(
            checklistable_type: 'catalog_item',
            checklistable_id: 123,
            include: 'checklist_template'
          )
        )
      )
    end

    it 'returns the response from proxy' do
      result = service.send(:call_fetch_checklist_template_mappings)
      expect(result).to eq(mock_response)
    end
  end

  describe '.fetch_checklist_template_mappings' do
    let(:workspace_id) { Workspace.primary_workspace_display_id }
    let(:checklistable_type) { 'catalog_item' }
    let(:checklistable_id) { 123 }
    let(:mock_response) { double('response', status: 200, body: { 'data' => [{ 'id' => 'CLTM-1' }] }) }
    let(:service_instance) { instance_double(described_class) }

    before do
      allow(described_class).to receive(:new).and_return(service_instance)
      allow(service_instance).to receive(:call).and_return(service_instance)
      allow(TaskService::Proxy).to receive(:call_api).and_return(mock_response)
    end

    context 'when service call is successful' do
      before do
        allow(service_instance).to receive(:error?).and_return(false)
        allow(service_instance).to receive(:data).and_return({ 'data' => [{ 'id' => 'CLTM-1' }] })
      end

      it 'creates service instance with correct parameters' do
        expect(described_class).to receive(:new).with(
          action: :fetch_checklist_template_mappings,
          workspace_id: workspace_id,
          checklistable_type: checklistable_type,
          checklistable_id: checklistable_id,
          include: nil
        ).and_return(service_instance)
        described_class.fetch_checklist_template_mappings(
          workspace_id: workspace_id,
          checklistable_type: checklistable_type,
          checklistable_id: checklistable_id
        )
      end

      it 'calls the service instance' do
        expect(service_instance).to receive(:call)
        described_class.fetch_checklist_template_mappings(
          workspace_id: workspace_id,
          checklistable_type: checklistable_type,
          checklistable_id: checklistable_id
        )
      end

      it 'returns service data' do
        result = described_class.fetch_checklist_template_mappings(
          workspace_id: workspace_id,
          checklistable_type: checklistable_type,
          checklistable_id: checklistable_id
        )
        expect(result).to eq({ 'data' => [{ 'id' => 'CLTM-1' }] })
      end

      it 'returns empty hash when data is nil' do
        allow(service_instance).to receive(:data).and_return(nil)
        result = described_class.fetch_checklist_template_mappings(
          workspace_id: workspace_id,
          checklistable_type: checklistable_type,
          checklistable_id: checklistable_id
        )
        expect(result).to eq({})
      end
    end

    context 'when service call fails' do
      before do
        allow(service_instance).to receive(:error?).and_return(true)
        allow(service_instance).to receive(:error_message).and_return('API call failed')
      end

      it 'raises ChecklistMappingsError with error message' do
        expect do
          described_class.fetch_checklist_template_mappings(
            workspace_id: workspace_id,
            checklistable_type: checklistable_type,
            checklistable_id: checklistable_id
          )
        end.to raise_error(TaskManagement::Service::ChecklistMappingsError, 'API call failed')
      end
    end
  end

  describe '#handle_response' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when status is 200 (success)' do
      let(:mock_response) { double('response', status: 200) }

      before do
        service.instance_variable_set(:@response, mock_response)
        allow(service).to receive(:handle_success_response)
      end

      it 'calls handle_success_response' do
        expect(service).to receive(:handle_success_response)
        service.send(:handle_response)
      end
    end

    context 'when status is 201 (success)' do
      let(:mock_response) { double('response', status: 201) }

      before do
        service.instance_variable_set(:@response, mock_response)
        allow(service).to receive(:handle_success_response)
      end

      it 'calls handle_success_response' do
        expect(service).to receive(:handle_success_response)
        service.send(:handle_response)
      end
    end

    context 'when status is 400 (client error)' do
      let(:mock_response) { double('response', status: 400) }

      before do
        service.instance_variable_set(:@response, mock_response)
        allow(service).to receive(:handle_client_error_response)
      end

      it 'calls handle_client_error_response' do
        expect(service).to receive(:handle_client_error_response)
        service.send(:handle_response)
      end
    end

    context 'when status is 500 (server error)' do
      let(:mock_response) { double('response', status: 500) }

      before do
        service.instance_variable_set(:@response, mock_response)
        allow(service).to receive(:handle_server_error_response)
      end

      it 'calls handle_server_error_response' do
        expect(service).to receive(:handle_server_error_response)
        service.send(:handle_response)
      end
    end

    context 'when status is unknown' do
      let(:mock_response) { double('response', status: 999) }

      before do
        service.instance_variable_set(:@response, mock_response)
        allow(service).to receive(:handle_unknown_status_response)
      end

      it 'calls handle_unknown_status_response' do
        expect(service).to receive(:handle_unknown_status_response)
        service.send(:handle_response)
      end
    end
  end

  describe '#handle_success_response' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:parsed_body) { { 'success' => true, 'data' => {} } }
    let(:mock_response) { double('response', status: 200, body: parsed_body) }

    before do
      service.instance_variable_set(:@response, mock_response)
      allow(service).to receive(:parse_response_body).and_return(parsed_body)
      allow(service).to receive(:log_success)
      allow(service).to receive(:build_success_result).and_return({ success: true })
    end

    it 'calls parse_response_body' do
      expect(service).to receive(:parse_response_body)
      service.send(:handle_success_response)
    end

    it 'calls log_success' do
      expect(service).to receive(:log_success)
      service.send(:handle_success_response)
    end

    it 'calls build_success_result with parsed body' do
      expect(service).to receive(:build_success_result).with(parsed_body)
      service.send(:handle_success_response)
    end

    it 'sets @result with success result' do
      success_result = { success: true }
      allow(service).to receive(:build_success_result).and_return(success_result)
      service.send(:handle_success_response)
      expect(service.result).to eq(success_result)
    end
  end

  describe '#handle_client_error_response' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:parsed_body) { { 'error' => 'Validation failed' } }
    let(:mock_response) { double('response', status: 400, body: parsed_body) }

    before do
      service.instance_variable_set(:@response, mock_response)
      allow(service).to receive(:parse_response_body).and_return(parsed_body)
      allow(service).to receive(:extract_error_message).and_return('Validation failed')
      allow(service).to receive(:log_error)
      allow(service).to receive(:build_error_result).and_return({ success: false })
    end

    it 'calls parse_response_body' do
      expect(service).to receive(:parse_response_body)
      service.send(:handle_client_error_response)
    end

    it 'calls extract_error_message with parsed body' do
      expect(service).to receive(:extract_error_message).with(parsed_body)
      service.send(:handle_client_error_response)
    end

    it 'calls log_error with error message' do
      expect(service).to receive(:log_error).with('Validation failed')
      service.send(:handle_client_error_response)
    end

    it 'calls build_error_result with error message, status, and parsed body' do
      expect(service).to receive(:build_error_result).with('Validation failed', 400, parsed_body)
      service.send(:handle_client_error_response)
    end

    it 'sets @result with error result' do
      error_result = { success: false }
      allow(service).to receive(:build_error_result).and_return(error_result)
      service.send(:handle_client_error_response)
      expect(service.result).to eq(error_result)
    end

    context 'when extract_error_message returns nil' do
      before do
        allow(service).to receive(:extract_error_message).and_return(nil)
      end

      it 'uses default error message' do
        expect(service).to receive(:log_error).with("Client error: #{mock_response.status}")
        service.send(:handle_client_error_response)
      end
    end
  end

  describe '#handle_server_error_response' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:parsed_body) { { 'error' => 'Internal server error' } }
    let(:mock_response) { double('response', status: 500, body: parsed_body) }

    before do
      service.instance_variable_set(:@response, mock_response)
      allow(service).to receive(:parse_response_body).and_return(parsed_body)
      allow(service).to receive(:extract_error_message).and_return('Internal server error')
      allow(service).to receive(:log_error)
      allow(service).to receive(:build_error_result).and_return({ success: false })
    end

    it 'calls parse_response_body' do
      expect(service).to receive(:parse_response_body)
      service.send(:handle_server_error_response)
    end

    it 'calls extract_error_message with parsed body' do
      expect(service).to receive(:extract_error_message).with(parsed_body)
      service.send(:handle_server_error_response)
    end

    it 'calls log_error with error message' do
      expect(service).to receive(:log_error).with('Internal server error')
      service.send(:handle_server_error_response)
    end

    it 'calls build_error_result with error message, status, and parsed body' do
      expect(service).to receive(:build_error_result).with('Internal server error', 500, parsed_body)
      service.send(:handle_server_error_response)
    end

    it 'sets @result with error result' do
      error_result = { success: false }
      allow(service).to receive(:build_error_result).and_return(error_result)
      service.send(:handle_server_error_response)
      expect(service.result).to eq(error_result)
    end

    context 'when extract_error_message returns nil' do
      before do
        allow(service).to receive(:extract_error_message).and_return(nil)
      end

      it 'uses default error message' do
        expect(service).to receive(:log_error).with("Server error: #{mock_response.status}")
        service.send(:handle_server_error_response)
      end
    end
  end

  describe '#handle_unknown_status_response' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:mock_response) { double('response', status: 999) }

    before do
      service.instance_variable_set(:@response, mock_response)
      allow(service).to receive(:log_error)
      allow(service).to receive(:build_error_result).and_return({ success: false })
    end

    it 'calls log_error with unknown status message' do
      expect(service).to receive(:log_error).with("Unknown response status: #{mock_response.status}")
      service.send(:handle_unknown_status_response)
    end

    it 'calls build_error_result with error message and status' do
      expect(service).to receive(:build_error_result).with("Unknown response status: #{mock_response.status}", 999)
      service.send(:handle_unknown_status_response)
    end

    it 'sets @result with error result' do
      error_result = { success: false }
      allow(service).to receive(:build_error_result).and_return(error_result)
      service.send(:handle_unknown_status_response)
      expect(service.result).to eq(error_result)
    end
  end

  describe '#handle_exception' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:exception) do
      ex = StandardError.new('Test exception')
      ex.set_backtrace(['/path/to/file.rb:10:in `method_name\'', '/path/to/file.rb:5:in `another_method\''])
      ex
    end

    before do
      allow(Rails.logger).to receive(:error)
      allow(service).to receive(:build_error_result).and_return({ success: false })
    end

    it 'logs error with exception message and backtrace' do
      expect(Rails.logger).to receive(:error) do |message|
        expect(message).to include('Exception calling task-service: Test exception')
        expect(message).to include(exception.backtrace.join("\n"))
      end
      service.send(:handle_exception, exception)
    end

    it 'calls build_error_result with error message, nil status, and exception data' do
      expect(service).to receive(:build_error_result).with(
        'Exception calling task-service: Test exception',
        nil,
        { exception: 'StandardError' }
      )
      service.send(:handle_exception, exception)
    end

    it 'sets @result with error result' do
      error_result = { success: false }
      allow(service).to receive(:build_error_result).and_return(error_result)
      service.send(:handle_exception, exception)
      expect(service.result).to eq(error_result)
    end
  end

  describe '#parse_response_body' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when body is blank' do
      let(:mock_response) { double('response', body: nil) }

      before do
        service.instance_variable_set(:@response, mock_response)
      end

      it 'returns empty hash' do
        result = service.send(:parse_response_body)
        expect(result).to eq({})
      end
    end

    context 'when body is a Hash' do
      let(:body_hash) { { 'key' => 'value' } }
      let(:mock_response) { double('response', body: body_hash) }

      before do
        service.instance_variable_set(:@response, mock_response)
      end

      it 'returns the hash directly' do
        result = service.send(:parse_response_body)
        expect(result).to eq(body_hash)
      end
    end

    context 'when body is a JSON string' do
      let(:json_string) { '{"key": "value"}' }
      let(:mock_response) { double('response', body: json_string) }

      before do
        service.instance_variable_set(:@response, mock_response)
      end

      it 'parses JSON and returns hash' do
        result = service.send(:parse_response_body)
        expect(result).to eq({ 'key' => 'value' })
      end
    end

    context 'when body is neither Hash nor String' do
      let(:mock_response) { double('response', body: 123) }

      before do
        service.instance_variable_set(:@response, mock_response)
      end

      it 'returns hash with raw_body key' do
        result = service.send(:parse_response_body)
        expect(result).to eq({ raw_body: 123 })
      end
    end

    context 'when JSON parsing fails' do
      let(:invalid_json) { 'invalid json' }
      let(:mock_response) { double('response', body: invalid_json) }

      before do
        service.instance_variable_set(:@response, mock_response)
        allow(Rails.logger).to receive(:warn)
      end

      it 'logs warning' do
        expect(Rails.logger).to receive(:warn) do |message|
          expect(message).to include('Failed to parse response body')
        end
        service.send(:parse_response_body)
      end

      it 'returns hash with raw_body key' do
        result = service.send(:parse_response_body)
        expect(result).to eq({ raw_body: invalid_json })
      end
    end
  end

  describe '#extract_error_message' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }

    context 'when parsed_body is not a Hash' do
      it 'returns nil' do
        result = service.send(:extract_error_message, 'not a hash')
        expect(result).to be_nil
      end
    end

    context 'when parsed_body has error key' do
      let(:parsed_body) { { 'error' => 'Error message' } }

      it 'returns error value' do
        result = service.send(:extract_error_message, parsed_body)
        expect(result).to eq('Error message')
      end
    end

    context 'when parsed_body has message key' do
      let(:parsed_body) { { 'message' => 'Message text' } }

      it 'returns message value' do
        result = service.send(:extract_error_message, parsed_body)
        expect(result).to eq('Message text')
      end
    end

    context 'when parsed_body has errors array with message' do
      let(:parsed_body) { { 'errors' => [{ 'message' => 'First error' }] } }

      it 'returns first error message' do
        result = service.send(:extract_error_message, parsed_body)
        expect(result).to eq('First error')
      end
    end

    context 'when parsed_body has none of the error keys' do
      let(:parsed_body) { { 'data' => 'some data' } }

      it 'returns nil' do
        result = service.send(:extract_error_message, parsed_body)
        expect(result).to be_nil
      end
    end
  end

  describe '#build_success_result' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:mock_response) { double('response', status: 200) }
    let(:data) { { 'key' => 'value' } }

    before do
      service.instance_variable_set(:@response, mock_response)
    end

    it 'returns hash with success: true' do
      result = service.send(:build_success_result, data)
      expect(result[:success]).to be true
    end

    it 'includes status from response' do
      result = service.send(:build_success_result, data)
      expect(result[:status]).to eq(200)
    end

    it 'includes data' do
      result = service.send(:build_success_result, data)
      expect(result[:data]).to eq(data)
    end

    it 'includes success message' do
      result = service.send(:build_success_result, data)
      expect(result[:message]).to eq('Task service API call successful')
    end

    context 'when data is not provided' do
      it 'uses empty hash as default' do
        result = service.send(:build_success_result)
        expect(result[:data]).to eq({})
      end
    end
  end

  describe '#build_error_result' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:mock_response) { double('response', status: 400) }
    let(:error_message) { 'Test error' }
    let(:status_code) { 400 }
    let(:error_data) { { 'field' => 'value' } }

    before do
      service.instance_variable_set(:@response, mock_response)
    end

    it 'returns hash with success: false' do
      result = service.send(:build_error_result, error_message, status_code, error_data)
      expect(result[:success]).to be false
    end

    it 'includes status' do
      result = service.send(:build_error_result, error_message, status_code, error_data)
      expect(result[:status]).to eq(status_code)
    end

    it 'includes error_message' do
      result = service.send(:build_error_result, error_message, status_code, error_data)
      expect(result[:error_message]).to eq(error_message)
    end

    it 'includes data' do
      result = service.send(:build_error_result, error_message, status_code, error_data)
      expect(result[:data]).to eq(error_data)
    end

    context 'when status is nil' do
      it 'uses response status' do
        result = service.send(:build_error_result, error_message, nil, error_data)
        expect(result[:status]).to eq(400)
      end
    end

    context 'when data is not provided' do
      it 'uses empty hash as default' do
        result = service.send(:build_error_result, error_message, status_code)
        expect(result[:data]).to eq({})
      end
    end

    context 'when response is nil' do
      before do
        service.instance_variable_set(:@response, nil)
      end

      it 'handles nil response gracefully' do
        result = service.send(:build_error_result, error_message, nil)
        expect(result[:status]).to be_nil
      end
    end
  end

  describe '#log_success' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:mock_response) { double('response', status: 200) }

    before do
      service.instance_variable_set(:@response, mock_response)
      allow(Rails.logger).to receive(:info)
    end

    it 'logs success message with action and status' do
      expect(Rails.logger).to receive(:info) do |message|
        expect(message).to include('TaskManagement::Service')
        expect(message).to include('Success')
        expect(message).to include('action=checklist_template_mappings')
        expect(message).to include('status=200')
      end
      service.send(:log_success)
    end
  end

  describe '#log_error' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:mock_response) { double('response', status: 400) }
    let(:error_message) { 'Test error message' }

    before do
      service.instance_variable_set(:@response, mock_response)
      allow(Rails.logger).to receive(:error)
    end

    it 'logs error message with action, status, and message' do
      expect(Rails.logger).to receive(:error) do |message|
        expect(message).to include('TaskManagement::Service')
        expect(message).to include('Error')
        expect(message).to include('action=checklist_template_mappings')
        expect(message).to include('status=400')
        expect(message).to include('message=Test error message')
      end
      service.send(:log_error, error_message)
    end

    context 'when response is nil' do
      before do
        service.instance_variable_set(:@response, nil)
      end

      it 'handles nil response gracefully' do
        expect(Rails.logger).to receive(:error) do |message|
          expect(message).to include('status=')
        end
        service.send(:log_error, error_message)
      end
    end
  end

  describe 'integration scenarios' do
    let(:service) { described_class.new(action: :checklist_template_mappings, **valid_params) }
    let(:mock_response) { double('response', status: 200, body: { 'success' => true }) }

    before do
      allow(TaskService::Proxy).to receive(:call_api).and_return(mock_response)
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
    end

    context 'successful API call' do
      it 'completes full flow successfully' do
        result = service.call
        expect(result.success?).to be true
        expect(result.data).to eq({ 'success' => true })
        expect(result.status).to eq(200)
      end
    end

    context 'client error API call' do
      let(:error_response) { double('response', status: 400, body: { 'error' => 'Bad request' }) }

      before do
        allow(TaskService::Proxy).to receive(:call_api).and_return(error_response)
      end

      it 'handles client error correctly' do
        result = service.call
        expect(result.success?).to be false
        expect(result.error?).to be true
        expect(result.status).to eq(400)
      end
    end

    context 'server error API call' do
      let(:error_response) { double('response', status: 500, body: { 'error' => 'Server error' }) }

      before do
        allow(TaskService::Proxy).to receive(:call_api).and_return(error_response)
      end

      it 'handles server error correctly' do
        result = service.call
        expect(result.success?).to be false
        expect(result.error?).to be true
        expect(result.status).to eq(500)
      end
    end

    context 'exception during API call' do
      before do
        allow(TaskService::Proxy).to receive(:call_api).and_raise(StandardError.new('Connection failed'))
      end

      it 'handles exception gracefully' do
        result = service.call
        expect(result.success?).to be false
        expect(result.error?).to be true
        expect(result.error_message).to include('Exception calling task-service')
      end
    end
  end
end
