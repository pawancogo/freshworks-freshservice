# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ServiceBot::VaContextSwitchDataStore, type: :model do
  let(:params) { { conversation_id: '123', channel_context: { group_id: '456', ext_channel_id:"null"}, responses: [intent_meta: { status: 'status' }], query_text: 'query text' } }
  let(:context_switch_data_store) { described_class.new(params: params) }

  describe '#call' do
    before do
      allow(User).to receive_message_chain(:current, :id).and_return('1')
      allow(BaseRedis).to receive(:set_key_and_expiry)
      allow(Account).to receive(:current).and_return(940000001)
    end

    it 'sets context switch metadata in Redis scoped by account_id and conversation_id' do
      expected_key = Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: 940000001, conversation_id: '123' }
      context_switch_data_store.call

      expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, kind_of(String), 86400)
    end

    it 'uses product_ticket_id when conversation_id is missing' do
      alt = described_class.new(
        params: {
          product_ticket_id: 'pt-fallback',
          channel_context: { group_id: '456', ext_channel_id: 'null' },
          responses: [{ intent_meta: { status: 'status' } }],
          query_text: 'q'
        }
      )
      expected_key = Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: 940000001, conversation_id: 'pt-fallback' }
      alt.call
      expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, kind_of(String), 86400)
    end

    it 'does not raise when query_text is nil' do
      params_with_nil_query = params.merge(query_text: nil)

      expect do
        described_class.new(params: params_with_nil_query).call
      end.not_to raise_error

      expect(BaseRedis).to have_received(:set_key_and_expiry)
    end
  end
end
