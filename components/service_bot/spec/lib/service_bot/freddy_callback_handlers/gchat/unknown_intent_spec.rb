# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent, type: :unit do
  def params(scope:)
    {
      query_text: 'test query',
      message_id: 'msg-trace-1',
      conversation_id: 'conv-123',
      channel_context: {
        scope: scope,
        channel_type: 'GCHAT',
        user_email: 'agent@example.com',
        channel_unique_id: 'gchat-ws',
        channel_message_id: 'msg-1'
      },
      responses: [{ intent_type: 'unknown', intent_meta: {} }]
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when scope is DM' do
      it 'delegates to Unknown::Dm handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm).to receive(:call).and_return('success')
        expect(described_class.new(params: params(scope: 'DM')).call).to eq('success')
      end
    end

    context 'when scope is GROUP' do
      it 'delegates to Unknown::Group handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group).to receive(:call).and_return('success')
        expect(described_class.new(params: params(scope: 'GROUP')).call).to eq('success')
      end
    end
  end
end
