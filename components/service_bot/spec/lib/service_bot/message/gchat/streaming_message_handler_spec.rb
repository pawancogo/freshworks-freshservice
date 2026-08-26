# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Message::Gchat::StreamingMessageHandler, type: :service do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::Message::Gchat::StreamingMessageHandler
      attr_accessor :params

      def initialize(params = {})
        @params = params
      end
    end
  end

  let(:channel_context) do
    {
      scope: 'DM',
      fs_request_id: 'test-request-123',
      channel_type: 'GCHAT'
    }
  end

  let(:params) { { channel_context: channel_context } }
  let(:handler) { dummy_class.new(params) }
  let(:payload) { { message: 'test message' } }

  before do
    allow(Account).to receive(:current).and_return(double(id: 123))
    allow(BaseRedis).to receive(:get_key).and_return(nil)
    allow(BaseRedis).to receive(:remove_key)
  end

  describe '#post_or_update_message' do
    let(:post_message_instance) { instance_double(ServiceBot::Actions::PostMessage) }
    let(:update_message_instance) { instance_double(ServiceBot::Actions::UpdateMessage) }

    before do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_instance)
      allow(ServiceBot::Actions::UpdateMessage).to receive(:new).and_return(update_message_instance)
      allow(post_message_instance).to receive(:call)
      allow(update_message_instance).to receive(:call)
    end

    context 'when stream_id is present' do
      before { allow(BaseRedis).to receive(:get_key).and_return('space-1.msg-1') }

      it 'calls UpdateMessage with the dot-joined gchat stream id merged into the payload and clears the cache' do
        # Belt-and-suspenders: even when a caller forgets to thread stream_id through the
        # payload factory, the mixin injects it here so UpdateMessage#url resolves to
        # /ext-messages/:stream_id (not an empty segment, which FreshConnect rejects with 405).
        expect(ServiceBot::Actions::UpdateMessage).to receive(:new).with(payload: payload.merge(stream_id: 'space-1.msg-1'))
        expect(update_message_instance).to receive(:call)
        expect(handler).to receive(:clear_stream_id)
        handler.post_or_update_message(payload)
      end

      it 'overrides any stale stream_id already present in the payload with the fresh Redis value' do
        stale_payload = payload.merge(stream_id: 'old-id')
        expect(ServiceBot::Actions::UpdateMessage).to receive(:new).with(payload: stale_payload.merge(stream_id: 'space-1.msg-1'))
        handler.post_or_update_message(stale_payload)
      end
    end

    context 'when stream_id is blank' do
      before { allow(BaseRedis).to receive(:get_key).and_return(nil) }

      it 'falls back to PostMessage' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: payload)
        expect(post_message_instance).to receive(:call)
        handler.post_or_update_message(payload)
      end
    end

    context 'when stream_id is an empty string' do
      # +BaseRedis.get_key(...).presence+ normalises empty strings to nil; we should POST fresh.
      before { allow(BaseRedis).to receive(:get_key).and_return('') }

      it 'falls back to PostMessage' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: payload)
        handler.post_or_update_message(payload)
      end
    end

    # Regression: +stream_id+ is backed by a Redis GET, so reading it multiple times
    # per invocation exposes a check/use race where another worker could flip the
    # key between the +.present?+ guard and the +.merge+, leading to a PUT with a
    # stale/blank id (FreshConnect silently drops those). Cache once per call.
    context 'Redis read caching' do
      it 'reads stream_id from Redis exactly once per post_or_update_message invocation' do
        expect(BaseRedis).to receive(:get_key).once.and_return('space-1.msg-1')
        handler.post_or_update_message(payload)
      end
    end
  end

  describe '#channel_context' do
    context 'when stream_id is present' do
      before { allow(BaseRedis).to receive(:get_key).and_return('space-1.msg-1') }

      it 'merges stream_id into the params channel_context' do
        expect(handler.send(:channel_context)).to eq(channel_context.merge(stream_id: 'space-1.msg-1'))
      end
    end

    context 'when stream_id is absent' do
      it 'returns the raw channel_context from params' do
        expect(handler.send(:channel_context)).to eq(channel_context)
      end
    end
  end

  describe '#reference_id' do
    it 'namespaces by fs_request_id so MESSAGE_DELIVERED can correlate the typing card' do
      expect(handler.send(:reference_id)).to eq('TYPING:test-request-123')
    end
  end

  describe '#draft_key' do
    it 'composes the Redis key scoped by account + reference_id' do
      expect(handler.send(:draft_key)).to eq('STREAM_ENTITY:123:TYPING:test-request-123')
    end
  end

  describe '#clear_stream_id' do
    it 'removes the Redis entry at #draft_key' do
      expect(BaseRedis).to receive(:remove_key).with(handler.send(:draft_key))
      handler.send(:clear_stream_id)
    end
  end
end
