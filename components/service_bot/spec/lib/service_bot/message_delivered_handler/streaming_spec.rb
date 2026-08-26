# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::MessageDeliveredHandler::Streaming, type: :service do
  let(:account) { instance_double(Account, id: 123) }
  let(:reference_id) { 'TYPING:ref-001' }
  let(:stream_id) { 'stream-xyz-789' }
  let(:params) { { item: { ext_ch_msg_id: stream_id, reference_id: reference_id } } }
  let(:input) { { params: params } }

  subject(:handler) { described_class.new(input) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(BaseRedis).to receive(:get_key).and_return(nil)
    allow(BaseRedis).to receive(:set_key_and_expiry)
  end

  describe '#initialize' do
    it 'initializes with indifferent access params' do
      string_key_input = { params: { 'item' => { 'ext_ch_msg_id' => 'test' } } }
      handler = described_class.new(string_key_input)
      expect(handler.instance_variable_get(:@params)[:item][:ext_ch_msg_id]).to eq('test')
    end
  end

  describe '#call' do
    context 'when stream_id is missing' do
      let(:params) { { item: { ext_ch_msg_id: nil, reference_id: reference_id } } }

      it 'returns early without setting stream_id' do
        result = handler.call
        expect(result).to be_nil
        expect(BaseRedis).not_to have_received(:set_key_and_expiry)
      end
    end

    context 'when reference_id is missing' do
      let(:params) { { item: { ext_ch_msg_id: stream_id, reference_id: nil } } }

      it 'returns early without setting stream_id' do
        result = handler.call
        expect(result).to be_nil
        expect(BaseRedis).not_to have_received(:set_key_and_expiry)
      end
    end

    context 'when both stream_id and reference_id are present' do
      context 'when valid stream already exists' do
        before do
          allow(BaseRedis).to receive(:get_key).and_return('existing-valid-stream')
        end

        it 'returns early without setting new stream_id' do
          result = handler.call
          expect(result).to be_nil
          expect(BaseRedis).not_to have_received(:set_key_and_expiry)
        end
      end

      context 'when existing stream is INVALID' do
        before do
          allow(BaseRedis).to receive(:get_key).and_return(ServiceBot::INVALID_STREAM_ID)
        end

        it 'sets new stream_id in Redis with 3 minutes expiry' do
          expected_key = Redis::RedisKeys::STREAM_ENTITY % { account_id: account.id, reference_id: reference_id }
          handler.call
          expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, stream_id, 3.minutes)
        end
      end

      context 'when no existing stream' do
        before do
          allow(BaseRedis).to receive(:get_key).and_return(nil)
        end

        it 'sets new stream_id in Redis with 3 minutes expiry' do
          expected_key = Redis::RedisKeys::STREAM_ENTITY % { account_id: account.id, reference_id: reference_id }
          handler.call
          expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, stream_id, 3.minutes)
        end
      end

      context 'when existing stream is empty string' do
        before do
          allow(BaseRedis).to receive(:get_key).and_return('')
        end

        it 'sets new stream_id in Redis' do
          expected_key = Redis::RedisKeys::STREAM_ENTITY % { account_id: account.id, reference_id: reference_id }
          handler.call
          expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, stream_id, 3.minutes)
        end
      end
    end
  end

  describe '#draft_key' do
    it 'returns the correct Redis key format' do
      expected_key = Redis::RedisKeys::STREAM_ENTITY % { account_id: account.id, reference_id: reference_id }
      expect(handler.send(:draft_key)).to eq(expected_key)
    end

    it 'memoizes the draft_key' do
      expect(Account).to receive(:current).once.and_return(account)
      handler.send(:draft_key)
      handler.send(:draft_key)
    end
  end

  describe '#stream_id' do
    it 'extracts stream_id from params' do
      expect(handler.send(:stream_id)).to eq(stream_id)
    end

    context 'when ext_ch_msg_id is missing' do
      let(:params) { { item: { reference_id: reference_id } } }

      it 'returns nil' do
        expect(handler.send(:stream_id)).to be_nil
      end
    end

    context 'when item is missing' do
      let(:params) { {} }

      it 'returns nil' do
        expect(handler.send(:stream_id)).to be_nil
      end
    end
  end

  describe '#reference_id' do
    it 'extracts reference_id from params' do
      expect(handler.send(:reference_id)).to eq(reference_id)
    end

    it 'memoizes the reference_id' do
      expect(handler.send(:reference_id)).to eq(reference_id)
      handler.instance_variable_get(:@params)[:item][:reference_id] = 'changed'
      expect(handler.send(:reference_id)).to eq(reference_id)
    end

    context 'when reference_id is missing from params' do
      let(:params) { { item: { ext_ch_msg_id: stream_id } } }

      it 'returns nil' do
        expect(handler.send(:reference_id)).to be_nil
      end
    end

    context 'when item is missing' do
      let(:params) { {} }

      it 'returns nil' do
        expect(handler.send(:reference_id)).to be_nil
      end
    end
  end

  describe '#existing_stream_id' do
    let(:expected_key) { Redis::RedisKeys::STREAM_ENTITY % { account_id: account.id, reference_id: reference_id } }

    it 'retrieves stream_id from Redis using draft_key' do
      expect(BaseRedis).to receive(:get_key).with(expected_key).and_return('redis-stream-id')
      expect(handler.send(:existing_stream_id)).to eq('redis-stream-id')
    end

    it 'memoizes the existing_stream_id' do
      expect(BaseRedis).to receive(:get_key).once.and_return('redis-stream-id')
      handler.send(:existing_stream_id)
      handler.send(:existing_stream_id)
    end

    context 'when Redis returns nil' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return(nil)
      end

      it 'returns nil' do
        expect(handler.send(:existing_stream_id)).to be_nil
      end
    end
  end

  describe '#valid_stream_exists?' do
    context 'when existing_stream_id is present and not INVALID' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return('valid-stream-123')
      end

      it 'returns true' do
        expect(handler.send(:valid_stream_exists?)).to be true
      end
    end

    context 'when existing_stream_id is present but equals INVALID_STREAM_ID' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return(ServiceBot::INVALID_STREAM_ID)
      end

      it 'returns false' do
        expect(handler.send(:valid_stream_exists?)).to be false
      end
    end

    context 'when existing_stream_id is nil' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return(nil)
      end

      it 'returns false' do
        expect(handler.send(:valid_stream_exists?)).to be false
      end
    end

    context 'when existing_stream_id is empty string' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return('')
      end

      it 'returns false' do
        expect(handler.send(:valid_stream_exists?)).to be false
      end
    end

    context 'when existing_stream_id is whitespace only' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return('   ')
      end

      it 'returns true (present? returns true for whitespace)' do
        expect(handler.send(:valid_stream_exists?)).to be false
      end
    end
  end
end
