# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Common::TicketOwnershipMismatchIntent, type: :unit do
  let(:account) { instance_double(Account, id: 42) }

  before { allow(Account).to receive(:current).and_return(account) }

  describe '#call' do
    it 'returns without writing Redis when conversation_id is blank' do
      expect(BaseRedis).not_to receive(:set_key_and_expiry)
      described_class.new(params: { metadata: {}, product_ticket_id: nil }.with_indifferent_access).call
    end

    it 'persists THREAD_OTHER_USER_INVOLVED when conversation_id is in metadata.channel_context' do
      key = Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % { account_id: 42, conversation_id: 'c1' }
      expect(BaseRedis).to receive(:set_key_and_expiry).with(key, true, 48.hours.to_i)
      described_class.new(
        params: { metadata: { channel_context: { conversation_id: 'c1' } } }.with_indifferent_access
      ).call
    end

    it 'falls back to product_ticket_id when metadata conversation_id is absent' do
      key = Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % { account_id: 42, conversation_id: 'pt-9' }
      expect(BaseRedis).to receive(:set_key_and_expiry).with(key, true, 48.hours.to_i)
      described_class.new(params: { product_ticket_id: 'pt-9' }.with_indifferent_access).call
    end

    it 'falls back to product_ticket_id when metadata has no channel_context (dig nil branch)' do
      key = Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % { account_id: 42, conversation_id: 'via-product' }
      expect(BaseRedis).to receive(:set_key_and_expiry).with(key, true, 48.hours.to_i)
      described_class.new(
        params: { metadata: { request_tag: 'x' }, product_ticket_id: 'via-product' }.with_indifferent_access
      ).call
    end

    it 'prefers metadata conversation_id over product_ticket_id when both are present' do
      key = Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % { account_id: 42, conversation_id: 'from-meta' }
      expect(BaseRedis).to receive(:set_key_and_expiry).with(key, true, 48.hours.to_i)
      described_class.new(
        params: {
          product_ticket_id: 'ignored-product',
          metadata: { channel_context: { conversation_id: 'from-meta' } }
        }.with_indifferent_access
      ).call
    end

    it 'uses product_ticket_id when metadata conversation_id is blank (presence fallback)' do
      key = Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % { account_id: 42, conversation_id: 'fallback-id' }
      expect(BaseRedis).to receive(:set_key_and_expiry).with(key, true, 48.hours.to_i)
      described_class.new(
        params: {
          product_ticket_id: 'fallback-id',
          metadata: { channel_context: { conversation_id: '' } }
        }.with_indifferent_access
      ).call
    end
  end
end
