# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::MessageIntent, type: :unit do
  def message_intent_params(annotations: [], message_source_type: nil)
    first_message = { type: 'text', message_content: { content: 'Hello' }, annotations: annotations }
    first_message[:message_source_type] = message_source_type if message_source_type
    {
      product_ticket_id: '42',
      product_user_id: 1,
      intent_params: {
        messages: [first_message]
      },
      metadata: {
        channel_context: {
          channel_type: 'support_portal',
          event_type: 'message_received',
          rts_channel: 'rts-1',
          request_id: 'req-1'
        }
      }
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when message_source_type maps to a registered handler' do
      it 'delegates to ShowMyTickets handler for SHOW_MY_TICKETS' do
        params = message_intent_params(message_source_type: 'SHOW_MY_TICKETS')
        handler_instance = instance_double(ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyTickets, call: true)

        expect(ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyTickets)
          .to receive(:new).with(params: params).and_return(handler_instance)
        expect(handler_instance).to receive(:call)

        described_class.new(params: params).call
      end

      it 'delegates to ShowMyApprovals handler for SHOW_MY_APPROVALS' do
        params = message_intent_params(message_source_type: 'SHOW_MY_APPROVALS')
        handler_instance = instance_double(ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyApprovals, call: true)

        expect(ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyApprovals)
          .to receive(:new).with(params: params).and_return(handler_instance)
        expect(handler_instance).to receive(:call)

        described_class.new(params: params).call
      end

      it 'delegates to ShowSpecificTicket handler for SHOW_SPECIFIC_TICKET' do
        params = message_intent_params(message_source_type: 'SHOW_SPECIFIC_TICKET')
        handler_instance = instance_double(ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowSpecificTicket, call: true)

        expect(ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowSpecificTicket)
          .to receive(:new).with(params: params).and_return(handler_instance)
        expect(handler_instance).to receive(:call)

        described_class.new(params: params).call
      end
    end

    context 'when message_source_type is not registered' do
      it 'falls back to BaseIntent#call (posts to RTS)' do
        params = message_intent_params(message_source_type: 'UNKNOWN_TYPE')

        expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).once
        described_class.new(params: params).call
      end
    end

    context 'when message_source_type is nil' do
      it 'falls back to BaseIntent#call (posts to RTS)' do
        params = message_intent_params

        expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).once
        described_class.new(params: params).call
      end
    end
  end

  describe '#source_handler' do
    it 'returns ShowMyTickets for SHOW_MY_TICKETS' do
      params = message_intent_params(message_source_type: 'SHOW_MY_TICKETS')
      intent = described_class.new(params: params)
      expect(intent.send(:source_handler)).to eq(ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyTickets)
    end

    it 'returns ShowMyApprovals for SHOW_MY_APPROVALS' do
      params = message_intent_params(message_source_type: 'SHOW_MY_APPROVALS')
      intent = described_class.new(params: params)
      expect(intent.send(:source_handler)).to eq(ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyApprovals)
    end

    it 'returns ShowSpecificTicket for SHOW_SPECIFIC_TICKET' do
      params = message_intent_params(message_source_type: 'SHOW_SPECIFIC_TICKET')
      intent = described_class.new(params: params)
      expect(intent.send(:source_handler)).to eq(ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowSpecificTicket)
    end

    it 'returns nil for unknown message_source_type' do
      params = message_intent_params(message_source_type: 'NONEXISTENT')
      intent = described_class.new(params: params)
      expect(intent.send(:source_handler)).to be_nil
    end

    it 'returns nil when message_source_type is absent' do
      params = message_intent_params
      intent = described_class.new(params: params)
      expect(intent.send(:source_handler)).to be_nil
    end
  end

  describe '#message_source_type' do
    it 'extracts message_source_type from the first message' do
      params = message_intent_params(message_source_type: 'SHOW_MY_TICKETS')
      intent = described_class.new(params: params)
      expect(intent.send(:message_source_type)).to eq('SHOW_MY_TICKETS')
    end

    it 'returns nil when message_source_type is not present' do
      params = message_intent_params
      intent = described_class.new(params: params)
      expect(intent.send(:message_source_type)).to be_nil
    end
  end

  describe '#template_name' do
    it 'returns :simple_message when annotations are blank' do
      intent = described_class.new(params: message_intent_params(annotations: []))
      expect(intent.send(:template_name)).to eq(:simple_message)
    end

    it 'returns :knowledge_source when a solution_article annotation is present' do
      intent = described_class.new(
        params: message_intent_params(annotations: [{ type: 'solution_article', data: { id: 1 } }])
      )
      expect(intent.send(:template_name)).to eq(:knowledge_source)
    end

    it 'returns :knowledge_source when a reference_link annotation is present' do
      intent = described_class.new(
          params: message_intent_params(annotations: [{ type: 'reference_link', data: { url: '/reference/link' } }])
      )
      expect(intent.send(:template_name)).to eq(:knowledge_source)
    end

    it 'returns :knowledge_source when a file annotation is present' do
      intent = described_class.new(
        params: message_intent_params(annotations: [{ type: 'file', data: { id: 'doc' } }])
      )
      expect(intent.send(:template_name)).to eq(:knowledge_source)
    end

    it 'returns :simple_message when annotations exist but are not knowledge source types' do
      intent = described_class.new(
        params: message_intent_params(
          annotations: [{ type: 'inline_highlight', data: {} }, { type: 'metadata_only', data: {} }]
        )
      )
      expect(intent.send(:template_name)).to eq(:simple_message)
    end

    it 'returns :knowledge_source when mixed annotations include at least one knowledge source type' do
      intent = described_class.new(
        params: message_intent_params(
          annotations: [
            { type: 'other', data: {} },
            { type: 'solution_article', data: { id: 99 } }
          ]
        )
      )
      expect(intent.send(:template_name)).to eq(:knowledge_source)
    end
  end

  describe '#template_params' do
    it 'includes message from message_text' do
      params = message_intent_params(annotations: [])
      intent = described_class.new(params: params)
      expect(intent.send(:template_params)).to eq(message: 'Hello')
    end
  end
end
