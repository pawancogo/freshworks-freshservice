# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::StaticActions::Base, type: :unit do
  include A3StaticActionParamsHelper

  let(:ticket_data) { [sample_ticket_data] }
  let(:params) { params_with_tickets(ticket_data) }
  let(:intent) { described_class.new(params: params) }

  describe '#call' do
    it 'posts message to RTS' do
      allow(intent).to receive(:tickets).and_return(ticket_data)
      allow(intent).to receive(:mime_type).and_return('text/md')
      allow(intent).to receive(:build_content).and_return({ summary_text: 'test', type: 'message', items: [] })

      expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).once
      intent.call
    end
  end

  describe '#message_payload' do
    before do
      allow(intent).to receive(:tickets).and_return(ticket_data)
      allow(intent).to receive(:mime_type).and_return('card/tickets')
      allow(intent).to receive(:build_content).and_return({ summary_text: 'test', type: 'ticket', items: [] })
    end

    it 'returns a hash with mime_type, message_id, content, and metadata' do
      payload = intent.send(:message_payload)

      expect(payload).to have_key(:mime_type)
      expect(payload).to have_key(:message_id)
      expect(payload).to have_key(:content)
      expect(payload).to have_key(:metadata)
    end

    it 'sets mime_type from the subclass' do
      payload = intent.send(:message_payload)
      expect(payload[:mime_type]).to eq('card/tickets')
    end

    it 'serializes content as JSON' do
      payload = intent.send(:message_payload)
      parsed = JSON.parse(payload[:content])
      expect(parsed).to include('summary_text' => 'test', 'type' => 'ticket')
    end

    it 'uses channel_context request_id as message_id' do
      payload = intent.send(:message_payload)
      expect(payload[:message_id]).to eq('req-456')
    end
  end

  describe '#build_metadata' do
    context 'when tickets are present' do
      before { allow(intent).to receive(:tickets).and_return(ticket_data) }

      it 'includes trace_id, conversation_id, annotations, and actions' do
        meta = intent.send(:build_metadata)

        expect(meta[:trace_id]).to eq('req-456')
        expect(meta[:conversation_id]).to eq('conv-123')
        expect(meta[:annotations]).to be_an(Array)
        expect(meta).to have_key(:actions)
      end
    end

    context 'when tickets are not present' do
      let(:params) { params_without_tickets }

      before { allow(intent).to receive(:tickets).and_return([]) }

      it 'does not include actions key' do
        meta = intent.send(:build_metadata)

        expect(meta[:trace_id]).to eq('req-456')
        expect(meta[:conversation_id]).to eq('conv-123')
        expect(meta).not_to have_key(:actions)
      end
    end
  end

  describe '#action_buttons' do
    it 'returns an empty array by default' do
      expect(intent.send(:action_buttons)).to eq([])
    end
  end

  describe '#request_status' do
    it 'returns the status from the request body' do
      expect(intent.send(:request_status)).to eq('open')
    end

    context 'when request body is a JSON string' do
      let(:params) { params_with_request_body_string(ticket_data, request_status: 'open') }

      it 'parses and returns the status' do
        expect(intent.send(:request_status)).to eq('open')
      end
    end

    context 'when no system_action_annotation exists' do
      let(:params) { params_with_no_annotations }

      it 'returns nil' do
        expect(intent.send(:request_status)).to be_nil
      end
    end
  end

end
