# frozen_string_literal: true

require 'spec_helper'

# Guards the real-world bug where Freshconnect silently dropped GChat streaming
# +PUT+ updates because the cached +stream_id+ was the full resource path
# +spaces/<space>/messages/<msg_id>+ (URL-encoded slashes did not route).
# This subclass strips the +spaces/<x>/messages/+ prefix at the *write* boundary
# so the rest of the stack -- streaming mixin, +UpdateMessage#url+, payload body --
# operates on the single-segment id Freshconnect expects.
RSpec.describe ServiceBot::Gchat::MessageDeliveredHandler::Streaming, type: :service do
  let(:account) { instance_double(Account, id: 123) }
  let(:reference_id) { 'TYPING:ref-001' }
  let(:msg_id) { 'hFFPvttR04s.BNJYC0VKDWg' }
  let(:full_resource_path) { "spaces/hmRh-SAAAAE/messages/#{msg_id}" }
  let(:expected_redis_key) do
    Redis::RedisKeys::STREAM_ENTITY % { account_id: account.id, reference_id: reference_id }
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(BaseRedis).to receive(:get_key).and_return(nil)
    allow(BaseRedis).to receive(:set_key_and_expiry)
  end

  describe '#stream_id' do
    it 'strips the spaces/<x>/messages/ prefix from a full GChat resource path' do
      handler = described_class.new(params: { item: { ext_ch_msg_id: full_resource_path, reference_id: reference_id } })
      expect(handler.send(:stream_id)).to eq(msg_id)
    end

    it 'is idempotent for an already-normalized single-segment id' do
      handler = described_class.new(params: { item: { ext_ch_msg_id: msg_id, reference_id: reference_id } })
      expect(handler.send(:stream_id)).to eq(msg_id)
    end

    it 'leaves unrecognized formats unchanged so we never silently mangle ids' do
      odd_value = 'spaces/onlyOneSegment'
      handler = described_class.new(params: { item: { ext_ch_msg_id: odd_value, reference_id: reference_id } })
      expect(handler.send(:stream_id)).to eq(odd_value)
    end

    it 'returns the blank value through (parent #call short-circuits on blank)' do
      handler = described_class.new(params: { item: { ext_ch_msg_id: nil, reference_id: reference_id } })
      expect(handler.send(:stream_id)).to be_nil
    end

    it 'works with string-keyed item hashes via with_indifferent_access' do
      handler = described_class.new(params: { item: { 'ext_ch_msg_id' => full_resource_path, 'reference_id' => reference_id } })
      expect(handler.send(:stream_id)).to eq(msg_id)
    end
  end

  describe '#call' do
    it 'persists the normalized message id (not the full resource path) to Redis' do
      described_class.new(params: { item: { ext_ch_msg_id: full_resource_path, reference_id: reference_id } }).call
      expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_redis_key, msg_id, 3.minutes)
    end

    it 'does not persist anything when ext_ch_msg_id is missing' do
      described_class.new(params: { item: { ext_ch_msg_id: nil, reference_id: reference_id } }).call
      expect(BaseRedis).not_to have_received(:set_key_and_expiry)
    end

    it 'overwrites stale INVALID stream entries with the normalized id' do
      allow(BaseRedis).to receive(:get_key).and_return(ServiceBot::INVALID_STREAM_ID)
      described_class.new(params: { item: { ext_ch_msg_id: full_resource_path, reference_id: reference_id } }).call
      expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_redis_key, msg_id, 3.minutes)
    end
  end
end
