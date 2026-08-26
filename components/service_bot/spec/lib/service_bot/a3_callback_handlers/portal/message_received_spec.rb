# frozen_string_literal: true

require 'rails_helper'
require_relative 'form_fallback_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::MessageReceived, type: :unit do
  include ServiceBot::A3CallbackHandlers::Portal::FormFallbackParamsHelper

  def message_received_params(intent: 'MESSAGE')
    {
      intent: intent,
      product_ticket_id: '42',
      product_user_id: 1,
      intent_params: {
        messages: [{ type: 'text', message_content: { content: 'Hello' } }]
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
    it 'routes MESSAGE intent to MessageIntent' do
      params = message_received_params(intent: 'MESSAGE')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Portal::MessageIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Portal::MessageIntent).to receive(:new).with(params: params).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes FORM_FALLBACK intent to FormFallbackIntent' do
      params = partial_form_fallback_params(catalog_id: 1)
      handler = instance_double(ServiceBot::A3CallbackHandlers::Portal::FormFallbackIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Portal::FormFallbackIntent).to receive(:new).with(params: params).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes FEEDBACK intent to FeedbackIntent' do
      params = message_received_params(intent: 'FEEDBACK')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Portal::FeedbackIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Portal::FeedbackIntent).to receive(:new).with(params: params).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes UNKNOWN intent to UnknownIntent' do
      params = message_received_params(intent: 'UNKNOWN')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Portal::UnknownIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Portal::UnknownIntent).to receive(:new).with(params: params).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'defaults to MessageIntent for unregistered intent' do
      params = message_received_params(intent: 'SOME_OTHER')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Portal::MessageIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Portal::MessageIntent).to receive(:new).with(params: params).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes SUGGEST_TICKET_CREATION intent to SuggestTicketCreationIntent' do
      params = message_received_params(intent: 'SUGGEST_TICKET_CREATION')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Portal::SuggestTicketCreationIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Portal::SuggestTicketCreationIntent).to receive(:new).with(params: params).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end
  end

  describe '#intent_type' do
    it 'returns intent from params' do
      params = message_received_params(intent: 'MESSAGE')
      expect(described_class.new(params: params).send(:intent_type)).to eq('MESSAGE')
    end
  end
end
