# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::EventHandlers::Msteams::MessageFailure, type: :unit do
  let(:account) { instance_double(Account, id: 123) }
  let(:params) { { item: { reference_id: 'TYPING:ref-123' } } }
  let(:input) { { params: params } }

  subject(:handler) { described_class.new(input) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#call' do
    let(:draft_key) { 'stream_entity:123:TYPING:ref-123' }

    before do
      stub_const('Redis::RedisKeys::STREAM_ENTITY', 'stream_entity:%{account_id}:%{reference_id}')
    end

    context 'when existing_stream_id is present' do
      before do
        allow(BaseRedis).to receive(:get_key).with(draft_key).and_return('some-id')
      end

      it 'does not set the redis key' do
        expect(BaseRedis).not_to receive(:set_key_and_expiry)
        handler.call
      end
    end

    context 'when draft_key is blank' do
      let(:params) { { item: { reference_id: nil } } }

      it 'does not set the redis key' do
        expect(BaseRedis).not_to receive(:set_key_and_expiry)
        handler.call
      end
    end

    context 'when existing_stream_id is nil and draft_key is present' do
      before do
        allow(BaseRedis).to receive(:get_key).with(draft_key).and_return(nil)
      end

      it 'sets the redis key with INVALID and 3min expiry' do
        expect(BaseRedis).to receive(:set_key_and_expiry).with(draft_key, 'INVALID', 3.minutes)
        handler.call
      end
    end
  end

  describe 'private methods' do
    it 'returns the correct reference_id' do
      expect(handler.send(:reference_id)).to eq('TYPING:ref-123')
    end

    it 'returns draft_key if reference_id is nil' do
      handler_with_nil_ref = described_class.new(params: { item: { reference_id: nil } })
      expect(handler_with_nil_ref.send(:draft_key)).to eq("STREAM_ENTITY:123:")
    end
  end

  describe '#reference_id_type' do
    context 'when reference_id is nil' do
      let(:params) { { item: { reference_id: nil } } }

      it 'returns nil' do
        expect(handler.send(:reference_id_type)).to be_nil
      end
    end

    context 'when reference_id does not contain colon' do
      let(:params) { { item: { reference_id: 'TYPING_WITHOUT_COLON' } } }

      it 'returns the entire reference_id' do
        expect(handler.send(:reference_id_type)).to eq('TYPING_WITHOUT_COLON')
      end
    end

    context 'when reference_id contains colon' do
      let(:params) { { item: { reference_id: 'TYPING:ref-123' } } }

      it 'returns the part before the first colon' do
        expect(handler.send(:reference_id_type)).to eq('TYPING')
      end
    end

    context 'when reference_id contains multiple colons' do
      let(:params) { { item: { reference_id: 'TYPING:ref:123:extra' } } }

      it 'returns the part before the first colon' do
        expect(handler.send(:reference_id_type)).to eq('TYPING')
      end
    end
  end
end
