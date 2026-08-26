# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::UnknownIntent, type: :unit do
  before { add_new_user(@account).make_current }

  describe '#call' do
    it 'calls post_message_to_handler' do
      params = unknown_intent_params
      intent = described_class.new(params: params)
      allow(intent).to receive(:post_message_to_handler)

      intent.call

      expect(intent).to have_received(:post_message_to_handler)
    end
  end

  describe '#template_name' do
    it 'returns :simple_message' do
      params = unknown_intent_params
      expect(described_class.new(params: params).send(:template_name)).to eq(:simple_message)
    end
  end

  describe '#template_params' do
    context 'when top-level message is present in params' do
      it 'returns the message from params' do
        params = unknown_intent_params(message: 'Custom message')
        intent = described_class.new(params: params)

        expect(intent.send(:template_params)).to eq({ message: 'Custom message' })
      end
    end

    context 'when top-level message is blank' do
      it 'returns raise_a_ticket message with flag' do
        params = unknown_intent_params(message: nil)
        intent = described_class.new(params: params)

        expected_message = I18n.t('answer_bot.templates.raise_a_ticket_message')
        expect(intent.send(:template_params)).to eq({ message: expected_message, raise_a_ticket: true })
      end
    end
  end

  private

  def unknown_intent_params(message: nil)
    {
      intent: 'UNKNOWN',
      product_ticket_id: '42',
      product_user_id: 'user-123',
      message: message,
      intent_params: {
        messages: [
          {
            type: 'text',
            message_content: { content: 'Unknown intent' },
            intent_meta: {}
          }
        ]
      },
      metadata: {
        channel_context: {
          channel_type: 'support_portal',
          event_type: 'message_received',
          rts_channel: 'rts-channel-123',
          request_id: 'req-123'
        }
      }
    }.with_indifferent_access
  end
end
