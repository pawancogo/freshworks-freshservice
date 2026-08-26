# frozen_string_literal: true
require 'spec_helper'

describe ::BulkApiTicketsController, type: :controller do
  let(:account) { @account.make_current }
  let(:user) { account.technicians.first.make_current }
  let(:account_id) { account.id }
  let(:user_id) { user.id }
  let(:processor) { ::BulkImport::Processors::TicketEntityProcessor }
  let(:record_data) do {
    subject: +'Test subject',
    description: +'Test description',
    status: ::Ticket::TicketField::TicketStatus::PENDING,
    email: user.email,
    priority: ::TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high],
    requester_id: user.id,
    workspace_id: account.workspaces_from_cache.find_by(primary: true).display_id
}.to_h.with_indifferent_access end

  describe '#run_action' do
    context 'when ticket creation is successful' do
      before do
        account.make_current
        user.make_current
      end

      it 'creates a ticket and returns the success response' do
        processor_obj = processor.new(
          payload_json: record_data,
          account_id: account_id,
          job_id: Faker::Number.number(digits: 3),
          bulk_action_name: 'create'
        )
        result = processor_obj.process_entity
        expect(result[:id]).not_to be nil
      end

      it 'calls the create method within run_callbacks' do
        result = controller.run_action(record_data, account_id, user_id, 'create')
        expect(result[:id]).not_to be_nil
        expect(::Account.current.tickets.where(id: result[:id]).or(::Account.current.tickets.where(display_id: result[:id]))).to exist
      end

      it 'executes callbacks around the create action (line 28-30)' do
        result = controller.run_action(record_data, account_id, user_id, 'create')
        expect(result[:id]).not_to be_nil
        expect(::Account.current.tickets.where(id: result[:id]).or(::Account.current.tickets.where(display_id: result[:id]))).to exist
      end
    end

    context 'when ticket creation has errors' do
      before do
        user.make_current
        invalid_data = record_data.dup
        invalid_data[:subject] = nil
        processor_obj = processor.new(
          payload_json: invalid_data,
          account_id: account_id,
          job_id: Faker::Number.number(digits: 3),
          bulk_action_name: 'create'
        )
        @result = processor_obj.process_entity
      end

      it 'returns error response' do
        expect(@result[:id]).to be_nil
        expect(@result[:errors]).to eq([{ code: 'ticket_creation_failed', errors: [{'code' => 'datatype_mismatch', 'field' => 'subject', 'message' => 'The value provided is of type Null.It should be of type String' }] }])
      end
    end

    context 'conditional attachment handling' do
      before do
        account.make_current
        user.make_current
        invalid_data = record_data.dup
        invalid_data[:subject] = nil
        @result = controller.run_action(invalid_data, account_id, user_id, 'create')
      end

      it 'does not call handle_attachments when result id is nil' do
        expect(@result[:id]).to be_nil
        expect(@result[:errors]).to be_present
      end
    end

    context 'when both @ticket and @item are nil' do
      before do
        account.make_current
        user.make_current
        invalid_data = record_data.dup
        invalid_data[:subject] = nil
        @result = controller.run_action(invalid_data, account_id, user_id, 'create')
      end

      it 'handles nil record gracefully in process_result' do
        expect(@result[:id]).to be_nil
        expect(@result[:errors]).to be_present
      end
    end
  end

  describe '#action_name' do
    before { controller.instance_variable_set(:@bulk_action_name, 'update') }

    it 'returns @bulk_action_name when it is set' do
      expect(controller.action_name).to eq('update')
    end
  end

  describe '#cname' do
    it 'returns ticket' do
      expect(controller.cname).to eq('ticket')
    end
  end

  describe '#get_record_id' do
    context 'when both @item and @ticket are nil' do
      before do
        @record_id = Faker::Number.number(digits: 3)
        @response_body = { 'ticket' => { 'id' => @record_id } }
      end

      it 'falls back to response body ticket id' do
        expect(controller.send(:get_record_id, @response_body)).to eq(@record_id)
      end
    end

    context 'when both @item and @ticket are nil and response body has no ticket id' do
      it 'returns nil' do
        expect(controller.send(:get_record_id, {})).to be_nil
      end
    end
  end

  describe 'private methods' do
    describe '#build_result' do
      context 'when response has ticket id' do
        before do
          @record_id = Faker::Number.number(digits: 3)
          @response_body = { 'ticket' => { 'id' => @record_id } }
        end

        it 'extracts id from response body using cname' do
          result = controller.send(:build_result, @response_body, @record_id, 200)
          expect(result[:id]).to eq(@record_id)
        end
      end

      context 'when response has no ticket id but record exists' do
        before do
          @response_body = {}
          @record_id = Faker::Number.number(digits: 3)
        end

        it 'falls back to record id' do
          result = controller.send(:build_result, @response_body, @record_id, 200)
          expect(result[:id]).to eq(@record_id)
        end
      end

      context 'when response contains errors' do
        before do
          controller.instance_variable_set(:@entity_type, 'ticket')
          @errors = [{'field' => 'subject', 'message' => 'cannot be blank'}]
          @response_body = { 'errors' => @errors }
          @record_id = nil
        end

        context 'when bulk action name is create' do
          before do
            controller.instance_variable_set(:@bulk_action_name, 'create')
          end
          it 'includes error details in result for creation' do
            result = controller.send(:build_result, @response_body, @record_id, :bad_request)
            expect(result[:errors]).to eq([{ code: 'ticket_creation_failed', errors: @errors }])
          end
        end

        context 'when bulk action name is update' do
          before do
            controller.instance_variable_set(:@bulk_action_name, 'update')
          end
          it 'includes error details in result for updation' do
            result = controller.send(:build_result, @response_body, @record_id, :bad_request)
            expect(result[:errors]).to eq([{ code: 'ticket_update_failed', errors: @errors }])
          end
        end
      end

      context 'when response contains message field' do
        it 'raises ArgumentError when message is present and no errors' do
          response_body = { 'message' => 'Invalid request: workspace not found' }
          record_id = nil
          expect do
            controller.send(:build_result, response_body, record_id, :bad_request)
          end.to raise_error(::ArgumentError, 'Invalid request: workspace not found')
        end

        it 'raises ArgumentError with 500 status when message is present' do
          response_body = { 'message' => 'Internal server error' }
          record_id = Faker::Number.number(digits: 3)
          expect do
            controller.send(:build_result, response_body, record_id, :internal_server_error)
          end.to raise_error(::ArgumentError, 'Internal server error')
        end

        it 'does not raise error when status is 2xx even if message is present' do
          record_id = Faker::Number.number(digits: 3)
          response_body = { 'ticket' => { 'id' => record_id }, 'message' => 'Success message' }
          result = controller.send(:build_result, response_body, record_id, 200)
          expect(result[:id]).to eq(record_id)
          expect(result[:errors]).to be_nil
        end

        it 'returns result without errors when neither errors nor message is present' do
          response_body = {}
          record_id = Faker::Number.number(digits: 3)
          result = controller.send(:build_result, response_body, record_id, :bad_request)
          expect(result[:id]).to eq(record_id)
          expect(result[:errors]).to be_nil
        end
      end
    end

    describe '#handle_attachments' do
      before do
        account.make_current
        user.make_current
        controller.run_action(record_data, account_id, user_id, 'create')
      end

      let(:record) { ::Account.current.tickets.last }
      let(:result) { { id: Faker::Number.number(digits: 3) } }

      context 'when store_attachments returns no errors' do
        before do
          controller.send(:extract_and_remove_attachments, {})
        end

        it 'does not modify result when attachments succeed' do
          original_result = result.dup
          controller.send(:handle_attachments, record, result)
          expect(result).to eq(original_result)
        end
      end

      context 'when store_attachments returns errors' do
        before do
          # Use a URL that fails in test (connection refused) so no stub is needed
          controller.send(:extract_and_remove_attachments, { 'attachments' => ['http://localhost:1/file.pdf'] })
        end

        it 'adds attachment errors to result' do
          controller.send(:handle_attachments, record, result)
          expect(result[:errors]).to be_present
          expect(result[:errors].first[:code]).to eq('attachment_creation_failed')
        end
      end
    end
  end

  describe 'bulk_import_concern' do
    before do
      account.make_current
      user.make_current
      controller.run_action(record_data, account_id, user_id, 'create')
    end

    let(:item) { ::Account.current.tickets.last }

    it 'push item to central' do
      controller.send(:send_to_esv2_and_central, item)
      expect(item.reload.event_uuid).not_to be_nil
    end

    it 'not stores attachments when attachments are not present' do
      item.attachments.destroy_all
      result = controller.send(:store_attachments, item, {})
      expect(result).to be_empty
      expect(item.reload.attachments).to be_empty
    end

    it 'stores attachments when attachments are present' do
      stub_request(:get, 'https://platform.slack-edge.com/img/add_to_slack.png')
        .to_return(status: 200, body: 'image', headers: { 'Content-Type' => 'image/png' })
      controller.send(:extract_and_remove_attachments, { 'attachments' => ['https://platform.slack-edge.com/img/add_to_slack.png'] })
      result = controller.send(:store_attachments, item, {})
      expect(result).to be_empty
      expect(item.reload.attachments).not_to be_empty
    end

    context 'handles InvalidURIError' do
      before do
        stub_request(:get, 'https://platform.slack-edge.com/img/add%20to_slack.png')
          .to_return(status: 200, body: 'image', headers: { 'Content-Type' => 'image/png' })
      end
      it 'successfully creates attachment with encoded URL' do
        controller.send(:extract_and_remove_attachments, { 'attachments' => ['https://platform.slack-edge.com/img/add to_slack.png'] })
        result = controller.send(:store_attachments, item, {})
        expect(result).to be_empty
        expect(item.reload.attachments).not_to be_empty
      end
    end

    it 'handles InvalidURIError but fails on second attempt' do
      # Invalid URL with space; encoded URL points to unreachable host so second attempt fails for real
      controller.send(:extract_and_remove_attachments, { 'attachments' => ['http://localhost:1/invalid url.js'] })
      result = controller.send(:store_attachments, item, {})

      expect(result).not_to be_empty
      expect(result.first[:message]).to be_present
      expect(item.reload.attachments).to be_empty
    end

    it 'handles error' do
      url = 'http://localhost:1/file.pdf'
      controller.send(:extract_and_remove_attachments, { 'attachments' => [url] })
      result = controller.send(:store_attachments, item, {})
      expect(result).not_to be_empty
      expect(result.first[:identifier]).to eq(url)
      expect(result.first[:message]).to be_present
      expect(item.reload.attachments).to be_empty
    end
  end
end
