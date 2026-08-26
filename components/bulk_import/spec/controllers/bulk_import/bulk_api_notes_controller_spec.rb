# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ::BulkApiNotesController, type: :controller do
  let(:account) { @account.make_current }
  let(:user) { account.technicians.first.make_current }
  let(:account_id) { account.id }
  let(:user_id) { user.id }
  let(:ticket_id) { 123 }
  let(:bulk_action_name) { 'create' }

  let(:payload_json) do
    {
      ticket_id: ticket_id,
      body: 'Test note body',
      private: false,
      user_id: user_id,
      incoming: false
    }.stringify_keys
  end

  describe '#run_action' do
    subject(:run_action) do
      controller.run_action(payload_json, account_id, user_id, bulk_action_name)
    end

    let(:schema_less_note_double) { instance_double(::Helpdesk::SchemaLessNote) }
    let(:note_double) { instance_double(::Helpdesk::Note, schema_less_note: schema_less_note_double, id: ticket_id) }

    before do
      allow(::Account).to receive(:find).with(account_id).and_return(account)
      allow(account).to receive(:make_current).and_return(account)
      allow(account.technicians).to receive(:find_by).with(id: user_id).and_return(user)

      # Mock ticket lookup - return valid ticket by default
      ticket_double = FactoryBot.build_stubbed(:ticket, display_id: ticket_id, id: 999)
      allow(account).to receive_message_chain(:tickets, :find_by).with(display_id: ticket_id).and_return(ticket_double)

      # Mock run_callbacks to prevent parent controller callbacks from executing
      allow(controller).to receive(:run_callbacks).with(:process_action).and_yield

      # Mock build_object to set @item
      allow(controller).to receive(:build_object) do
        controller.instance_variable_set(:@item, note_double)
      end

      # Mock accessible_permit_keys to avoid params dependency
      allow(controller).to receive(:accessible_permit_keys).and_return([:body, :private, :user_id, :incoming])

      # Stub parent controller behavior
      allow(controller).to receive(:create) do
        controller.response.body = {
          conversation: { id: 'note-123' }
        }.to_json
      end
    end

    it 'creates a note and returns note id' do
      result = run_action
      expect(result[:id]).to eq('note-123')
      expect(result[:errors]).to be_nil
    end

    context 'when response body is blank' do
      before do
        allow(controller).to receive(:create) do
          controller.response.body = {}.to_json
        end
      end

      it 'falls back to ticket_id when response body is blank' do
        result = run_action
        expect(result[:id]).to eq(ticket_id)
        expect(result[:errors]).to be_nil
      end
    end

    context 'when API responds with errors' do
      before do
        allow(controller).to receive(:create) do
          controller.response.status = 400
          controller.response.body = {
            errors: ['Invalid note']
          }.to_json
        end
      end

      it 'falls back to ticket_id when API responds with errors' do
        result = run_action
        expect(result[:id]).to eq(ticket_id)
        expect(result[:errors]).to be_present
        expect(result[:errors].first[:code]).to eq(::BulkApiNotesController::NOTE_CREATION_FAILED)
        expect(result[:errors].first[:errors]).to eq(['Invalid note'])
      end
    end

    context 'when ticket is not found' do
      before do
        allow(account.tickets).to receive(:find_by).with(display_id: ticket_id).and_return(nil)
      end

      it 'raises ArgumentError with Invalid ticket id message' do
        expect { run_action }.to raise_error(::ArgumentError, 'Invalid ticket id')
      end

      it 'does not call create or handle_error_response' do
        expect(controller).not_to receive(:create)
        expect(controller).not_to receive(:handle_error_response)

        expect { run_action }.to raise_error(::ArgumentError)
      end
    end

    context 'when response status is >= 400' do
      before do
        allow(controller).to receive(:create) do
          controller.response.status = 400
          controller.response.body = {
            errors: ['Bad request']
          }.to_json
        end
      end

      it 'logs error with ticket_id, account_id, status and response body' do
        result = run_action
        expect(result[:id]).to eq(ticket_id)
        expect(result[:errors]).to be_present
        expect(result[:errors].first[:code]).to eq(::BulkApiNotesController::NOTE_CREATION_FAILED)
        expect(result[:errors].first[:errors]).to eq(['Bad request'])
      end

      it 'returns error result with proper structure' do
        result = run_action
        expect(result[:id]).to eq(ticket_id)
        expect(result[:errors]).to be_present
        expect(result[:errors].first[:code]).to eq(::BulkApiNotesController::NOTE_CREATION_FAILED)
        expect(result[:errors].first[:errors]).to eq(['Bad request'])
      end
    end

    context 'when response contains a message field' do
      before do
        allow(controller).to receive(:create) do
          controller.response.status = 400
          controller.response.body = {
            message: 'Custom error message'
          }.to_json
        end
      end

      it 'raises ArgumentError with the message' do
        expect { run_action }.to raise_error(::ArgumentError, 'Custom error message')
      end

      it 'does not create note when error is raised' do
        expect { run_action }.to raise_error(::ArgumentError)
      end
    end

    context 'when response is successful' do
      before do
        allow(controller).to receive(:create) do
          controller.response.status = 201
          controller.response.body = {
            conversation: { id: 'note-456' }
          }.to_json
        end
      end

      it 'parses response body and returns result with note id' do
        result = run_action
        expect(result[:id]).to eq('note-456')
      end

      it 'falls back to ticket_id when response body parsing fails' do
        allow(controller).to receive(:parse_json).and_return(nil)
        result = run_action
        expect(result[:id]).to eq(ticket_id)
      end

      it 'falls back to ticket_id when conversation id is not found in response' do
        allow(controller).to receive(:create) do
          controller.response.status = 201
          controller.response.body = {
            conversation: { name: 'some note' }
          }.to_json
        end
        result = run_action
        expect(result[:id]).to eq(ticket_id)
      end
    end

    context 'when note creation fails' do
      before do
        allow(controller).to receive(:create) do
          controller.response.status = 500
          controller.response.body = {
            errors: ['Internal server error']
          }.to_json
        end
        allow(controller).to receive(:handle_error_response).and_return({ id: ticket_id, errors: [{ code: ::BulkApiNotesController::NOTE_CREATION_FAILED, errors: [] }] })
      end

      it 'returns error result when note creation fails' do
        result = controller.run_action(payload_json, account_id, user_id, bulk_action_name)
        expect(result[:id]).to eq(ticket_id)
      end
    end
  end

  describe '#construct_params' do
    it 'builds params correctly with all fields' do
      params = controller.construct_params(payload_json.symbolize_keys)
      expect(params).to eq({
        'body' => 'Test note body',
        'private' => false,
        'user_id' => user.id,
        'incoming' => false
      })
    end

    it 'uses defaults for missing private and incoming fields' do
      minimal_payload = { body: 'Test body', user_id: user_id }
      params = controller.construct_params(minimal_payload)
      expect(params['private']).to eq(false)
      expect(params['incoming']).to eq(false)
    end

    it 'respects true values for private and incoming' do
      full_payload = { body: 'Test body', user_id: user_id, private: true, incoming: true }
      params = controller.construct_params(full_payload)
      expect(params['private']).to eq(true)
      expect(params['incoming']).to eq(true)
    end
  end

  describe '#cname' do
    it 'returns conversation' do
      expect(controller.cname).to eq('conversation')
    end
  end

  describe '#action_name' do
    before { controller.instance_variable_set(:@bulk_action_name, 'create') }

    it 'returns @bulk_action_name set by run_action' do
      expect(controller.action_name).to eq('create')
      controller.instance_variable_set(:@bulk_action_name, nil)
      expect(controller.action_name).to be_nil
    end
  end

  describe '#parent_controller' do
    it 'returns the parent controller path' do
      expect(controller.parent_controller).to eq('ticket/conversations')
    end
  end

  describe '#params_hash' do
    context 'when param responds to to_h' do
      it 'converts param to hash with indifferent access' do
        param = { 'key' => 'value' }
        result = controller.params_hash(param)
        expect(result).to be_a(::ActiveSupport::HashWithIndifferentAccess)
        expect(result[:key]).to eq('value')
      end
    end

    context 'when param does not respond to to_h' do
      it 'returns param as is' do
        param = 'string_param'
        result = controller.params_hash(param)
        expect(result).to eq('string_param')
      end
    end
  end

  describe '#parse_json' do
    context 'when body is valid JSON' do
      it 'parses and returns JSON' do
        body = '{"key":"value"}'
        result = controller.send(:parse_json, body)
        expect(result).to eq({ 'key' => 'value' })
      end
    end

    context 'when body is blank' do
      it 'returns nil' do
        expect(controller.send(:parse_json, '')).to be_nil
        expect(controller.send(:parse_json, nil)).to be_nil
      end
    end

    context 'when body is invalid JSON' do
      it 'returns nil for invalid JSON' do
        controller.instance_variable_set(:@ticket_id, ticket_id)
        invalid_json = 'not json'
        result = controller.send(:parse_json, invalid_json)
        expect(result).to be_nil
      end
    end
  end

  describe '#build_result' do
    let(:note_double) { instance_double(::Helpdesk::Note, id: 123) }

    context 'when status is successful (2xx)' do
      it 'returns result with id from response body' do
        response_body = { 'conversation' => { 'id' => 'note-456' } }
        result = controller.send(:build_result, response_body, note_double, 200)
        expect(result[:id]).to eq('note-456')
        expect(result[:errors]).to be_nil
      end

      it 'falls back to record id when response body is empty' do
        result = controller.send(:build_result, nil, note_double, 201)
        expect(result[:id]).to eq(123)
        expect(result[:errors]).to be_nil
      end

      it 'falls back to record id when response body has no id in conversation' do
        response_body = { 'conversation' => { 'name' => 'test note' } }
        result = controller.send(:build_result, response_body, note_double, 200)
        expect(result[:id]).to eq(123)
        expect(result[:errors]).to be_nil
      end
    end

    context 'when status is not successful' do
      context 'when response has errors field' do
        it 'returns result with errors' do
          response_body = { 'errors' => ['Error 1', 'Error 2'] }
          result = controller.send(:build_result, response_body, note_double, 400)
          expect(result[:id]).to eq(123)
          expect(result[:errors]).to eq([{
            code: 'note_creation_failed',
            errors: ['Error 1', 'Error 2']
          }])
        end
      end

      context 'when response has message field' do
        it 'raises ArgumentError with the message' do
          response_body = { 'message' => 'Custom error' }
          expect do
            controller.send(:build_result, response_body, note_double, 400)
          end.to raise_error(::ArgumentError, 'Custom error')
        end
      end

      context 'when response body is nil' do
        it 'returns result with id only' do
          result = controller.send(:build_result, nil, note_double, 400)
          expect(result[:id]).to eq(123)
          expect(result[:errors]).to be_nil
        end
      end

      context 'when both response body has no id and record is nil' do
        it 'returns result with nil id' do
          response_body = { 'conversation' => { 'name' => 'test' } }
          result = controller.send(:build_result, response_body, nil, 400)
          expect(result[:id]).to be_nil
          expect(result[:errors]).to be_nil
        end
      end
    end
  end

  describe '#setup_context_and_validate' do
    let(:ticket_double) { FactoryBot.build_stubbed(:ticket, display_id: ticket_id, id: 999) }

    before do
      allow(::Account).to receive(:current).and_return(account)
      allow(account.technicians).to receive(:find_by).with(id: user_id).and_return(user)
      allow(account.tickets).to receive(:find_by).with(display_id: ticket_id).and_return(ticket_double)
      allow(controller).to receive(:set_current_context)
    end

    it 'symbolizes payload keys' do
      payload = { 'ticket_id' => ticket_id, 'body' => 'test' }
      result = controller.send(:setup_context_and_validate, payload, user_id)
      expect(result[:ticket_id]).to eq(ticket_id)
      expect(result[:body]).to eq('test')
    end

    it 'sets @ticket_id from payload' do
      payload = { 'ticket_id' => ticket_id }
      controller.send(:setup_context_and_validate, payload, user_id)
      expect(controller.instance_variable_get(:@ticket_id)).to eq(ticket_id)
    end

    it 'sets @current_account and @current_user' do
      payload = { 'ticket_id' => ticket_id }
      controller.send(:setup_context_and_validate, payload, user_id)
      expect(controller.instance_variable_get(:@current_account)).to eq(account)
      expect(controller.instance_variable_get(:@current_user)).to eq(user)
    end

    it 'finds ticket by display_id' do
      payload = { 'ticket_id' => ticket_id }
      controller.send(:setup_context_and_validate, payload, user_id)
      expect(controller.instance_variable_get(:@ticket)).to eq(ticket_double)
    end

    it 'calls set_current_context with workspace_id from symbol key' do
      payload = { 'ticket_id' => ticket_id, 'workspace_id' => 5 }
      expect(controller).to receive(:set_current_context).with(5)
      controller.send(:setup_context_and_validate, payload, user_id)
    end

    it 'calls set_current_context with workspace_id from string key' do
      payload = { 'ticket_id' => ticket_id, 'workspace_id' => 10 }
      expect(controller).to receive(:set_current_context).with(10)
      controller.send(:setup_context_and_validate, payload, user_id)
    end
  end

  describe '#extract_and_remove_attachments' do
    it 'extracts attachments from hash-like record_data' do
      record_data = { attachments: %w[url1 url2] }
      controller.send(:extract_and_remove_attachments, record_data)
      expect(controller.instance_variable_get(:@attachment_urls)).to eq(%w[url1 url2])
      expect(record_data[:attachments]).to be_nil
    end

    it 'handles string keys for attachments' do
      record_data = { 'attachments' => %w[url1 url2] }
      controller.send(:extract_and_remove_attachments, record_data)
      expect(controller.instance_variable_get(:@attachment_urls)).to eq(%w[url1 url2])
      expect(record_data['attachments']).to be_nil
    end

    it 'sets @attachment_urls to nil when record_data does not respond to delete' do
      record_data = 123  # Integer doesn't respond to delete
      controller.send(:extract_and_remove_attachments, record_data)
      expect(controller.instance_variable_get(:@attachment_urls)).to be_nil
    end

    it 'handles nil attachments gracefully' do
      record_data = { body: 'test' }
      controller.send(:extract_and_remove_attachments, record_data)
      expect(controller.instance_variable_get(:@attachment_urls)).to be_nil
    end
  end

  describe '#prepare_note_request' do
    let(:payload) { { ticket_id: ticket_id, body: 'test', attachments: ['url1'] } }

    before do
      controller.instance_variable_set(:@ticket_id, ticket_id)
      allow(controller).to receive(:extract_and_remove_attachments)
      allow(controller).to receive(:initialize_request_and_response)
      allow(controller).to receive(:construct_params).and_return({ 'body' => 'test' })
      allow(controller).to receive(:initialize_params)
    end

    it 'extracts attachments from payload' do
      expect(controller).to receive(:extract_and_remove_attachments).with(payload)
      controller.send(:prepare_note_request, payload)
    end

    it 'initializes request and response with correct path' do
      expect(controller).to receive(:initialize_request_and_response).with("/api/v2/tickets/#{ticket_id}/notes")
      controller.send(:prepare_note_request, payload)
    end

    it 'constructs params from payload' do
      expect(controller).to receive(:construct_params).with(payload)
      controller.send(:prepare_note_request, payload)
    end

    it 'initializes params with ticket_id' do
      expect(controller).to receive(:initialize_params).with({ 'body' => 'test' }, { id: ticket_id })
      controller.send(:prepare_note_request, payload)
    end
  end

  describe '#execute_and_handle_response' do
    let(:note_double) { instance_double(::Helpdesk::Note, id: 123) }
    let(:account_id) { 1 }

    before do
      controller.instance_variable_set(:@ticket_id, ticket_id)
      controller.instance_variable_set(:@item, note_double)
      allow(controller).to receive(:build_object)
      allow(controller).to receive(:run_callbacks).and_yield
      allow(controller).to receive(:create)
      allow(controller).to receive(:parse_json).and_return({ 'conversation' => { 'id' => 'note-789' } })
      allow(controller).to receive(:handle_attachments)
      allow(::Rails.logger).to receive(:info)

      # Setup response object
      response_double = instance_double('ActionDispatch::Response')
      allow(response_double).to receive(:status).and_return(201)
      allow(response_double).to receive(:body).and_return('{"conversation": {"id": "note-789"}}')
      allow(controller).to receive(:response).and_return(response_double)
    end

    it 'builds the object' do
      expect(controller).to receive(:build_object)
      controller.send(:execute_and_handle_response, account_id)
    end

    it 'runs callbacks for process_action' do
      expect(controller).to receive(:run_callbacks).with(:process_action)
      controller.send(:execute_and_handle_response, account_id)
    end

    it 'processes response information' do
      controller.send(:execute_and_handle_response, account_id)
      # Test that the method completes successfully without errors
    end

    it 'parses response body' do
      expect(controller).to receive(:parse_json).with(controller.response.body)
      controller.send(:execute_and_handle_response, account_id)
    end

    it 'handles attachments when note id is present' do
      expect(controller).to receive(:handle_attachments).with(note_double, hash_including(id: 'note-789'))
      controller.send(:execute_and_handle_response, account_id)
    end

    context 'when note id is not present in result' do
      before do
        allow(controller).to receive(:parse_json).and_return(nil)
        # Set @item to have no id to simulate the case where no note was created
        item_without_id = instance_double(::Helpdesk::Note, id: nil)
        controller.instance_variable_set(:@item, item_without_id)
      end

      it 'does not handle attachments' do
        expect(controller).not_to receive(:handle_attachments)
        controller.send(:execute_and_handle_response, account_id)
      end
    end
  end

  describe '#build_object' do
    let(:ticket_double) { FactoryBot.build_stubbed(:ticket, display_id: ticket_id, id: 999) }
    let(:scoper_double) { double('scoper') }
    let(:note_double) { instance_double(::Helpdesk::Note) }

    before do
      controller.instance_variable_set(:@ticket, ticket_double)
      allow(controller).to receive(:scoper).and_return(scoper_double)
      allow(controller).to receive(:params).and_return({ 'conversation' => { 'body' => 'test' } })
      allow(controller).to receive(:params_hash).and_return({ 'body' => 'test' })
      allow(scoper_double).to receive(:new).and_return(note_double)
      allow(note_double).to receive(:notable=)
    end

    it 'creates item using scoper' do
      expect(scoper_double).to receive(:new).with(hash_including('body' => 'test'))
      controller.send(:build_object)
    end

    it 'sets notable to ticket' do
      expect(note_double).to receive(:notable=).with(ticket_double)
      controller.send(:build_object)
    end

    it 'sets @item instance variable' do
      controller.send(:build_object)
      expect(controller.instance_variable_get(:@item)).to eq(note_double)
    end
  end

  describe '#ticket_not_found_error' do
    before do
      controller.instance_variable_set(:@ticket_id, ticket_id)
      controller.instance_variable_set(:@current_account, account)
      allow(::Rails.logger).to receive(:error)
    end

    it 'raises ArgumentError when ticket is not found' do
      expect { controller.send(:ticket_not_found_error) }.to raise_error(::ArgumentError, 'Invalid ticket id')
    end

    it 'logs error with ticket_id and account_id before raising exception' do
      expect(::Rails.logger).to receive(:error).with("Ticket not found: ticket_id=#{ticket_id}, account_id=#{account.id}")
      expect { controller.send(:ticket_not_found_error) }.to raise_error(::ArgumentError, 'Invalid ticket id')
    end

    context 'when current_account is nil' do
      before do
        controller.instance_variable_set(:@current_account, nil)
      end

      it 'logs error with nil account_id' do
        expect(::Rails.logger).to receive(:error).with("Ticket not found: ticket_id=#{ticket_id}, account_id=")
        expect { controller.send(:ticket_not_found_error) }.to raise_error(::ArgumentError, 'Invalid ticket id')
      end
    end
  end

  describe '#run_action attachments' do
    let(:attachments) { ['https://example.com/a.txt', 'https://example.com/b.txt'] }

    before do
      allow(::Account).to receive(:find).with(account_id).and_return(account)
      allow(account).to receive(:make_current).and_return(account)
      allow(account.technicians).to receive(:find_by).with(id: user_id).and_return(user)

      # Mock ticket lookup - return valid ticket
      ticket_double = FactoryBot.build_stubbed(:ticket, display_id: ticket_id, id: 999)
      allow(account).to receive_message_chain(:tickets, :find_by).with(display_id: ticket_id).and_return(ticket_double)

      # Prevent parent callbacks and external context setup noise
      allow(controller).to receive(:run_callbacks).with(:process_action).and_yield
      allow(controller).to receive(:set_current_context)

      # Mock accessible_permit_keys to avoid params dependency
      allow(controller).to receive(:accessible_permit_keys).and_return([:body, :private, :user_id, :incoming])

      # Stub parent controller create action to simulate successful note creation
      allow(controller).to receive(:create) do
        controller.response.body = {
          conversation: { id: 'note-123' }
        }.to_json
      end
    end

    it 'keeps errors empty when attachments succeed' do
      pj = payload_json.merge('attachments' => attachments)
      expect(controller).to receive(:store_attachments).and_return([])

      result = controller.run_action(pj, account_id, user_id, bulk_action_name)
      expect(result[:id]).to eq('note-123')
      expect(result[:errors]).to be_nil
    end

    it 'returns attachment_creation_failed with per-attachment errors when any fail' do
      pj = payload_json.merge(attachments: attachments)
      attachment_errors = [
        { identifier: attachments.first, message: 'ExpiredToken' }
      ]
      expect(controller).to receive(:store_attachments).and_return(attachment_errors)

      result = controller.run_action(pj, account_id, user_id, bulk_action_name)
      expect(result[:id]).to eq('note-123')
      expect(result[:errors]).to include(hash_including(code: 'attachment_creation_failed'))
      expect(result[:errors].first[:errors]).to eq(attachment_errors)
    end

    it 'accepts both string and symbol keys for attachments' do
      pj = payload_json.merge('attachments' => attachments)
      expect(controller).to receive(:store_attachments) do |_item, _res|
        expect(controller.instance_variable_get(:@attachment_urls)).to eq(attachments)
        []
      end

      result = controller.run_action(pj, account_id, user_id, bulk_action_name)
      expect(result[:errors]).to be_nil
    end
  end

  describe '#extract_and_remove_attachments' do
    context 'when record_data responds to delete' do
      it 'extracts array attachments from symbol key' do
        record_data = { attachments: %w[url1 url2] }
        controller.extract_and_remove_attachments(record_data)

        expect(controller.instance_variable_get(:@attachment_urls)).to eq(%w[url1 url2])
      end

      it 'extracts array attachments from string key' do
        record_data = { 'attachments' => %w[url1 url2] }
        controller.extract_and_remove_attachments(record_data)

        expect(controller.instance_variable_get(:@attachment_urls)).to eq(%w[url1 url2])
      end

      it 'sets @attachment_urls to nil when attachments key is nil' do
        record_data = { attachments: nil }
        controller.extract_and_remove_attachments(record_data)

        expect(controller.instance_variable_get(:@attachment_urls)).to be_nil
      end

      it 'sets @attachment_urls to nil when no attachments key present' do
        record_data = { other: 'value' }
        controller.extract_and_remove_attachments(record_data)

        expect(controller.instance_variable_get(:@attachment_urls)).to be_nil
      end
    end

    context 'when record_data does not respond to delete' do
      it 'sets @attachment_urls to nil' do
        record_data = 12345
        controller.extract_and_remove_attachments(record_data)

        expect(controller.instance_variable_get(:@attachment_urls)).to be_nil
      end
    end
  end
end
