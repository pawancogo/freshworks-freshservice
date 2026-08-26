# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Message::Slack::StreamingMessageHandler, type: :service do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::Message::Slack::StreamingMessageHandler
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
      channel_type: 'SLACK'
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

    context 'when dm_scope? is true and stream_id is present' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return('stream-123')
      end

      it 'calls UpdateMessage and clears stream_id' do
        expect(ServiceBot::Actions::UpdateMessage).to receive(:new).with(payload: payload)
        expect(update_message_instance).to receive(:call)
        expect(handler).to receive(:clear_stream_id)
        handler.post_or_update_message(payload)
      end
    end

    context 'when dm_scope? is false' do
      let(:channel_context) do
        {
          scope: 'GROUP',
          fs_request_id: 'test-request-123',
          channel_type: 'SLACK'
        }
      end

      it 'calls PostMessage' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: payload)
        expect(post_message_instance).to receive(:call)

        handler.post_or_update_message(payload)
      end
    end

    context 'when dm_scope? is true but no stream_id' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return(nil)
      end

      it 'calls PostMessage' do
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: payload)
        expect(post_message_instance).to receive(:call)

        handler.post_or_update_message(payload)
      end
    end
  end

  describe '#channel_context' do
    context 'when stream_id is present' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return('stream-123')
      end

      it 'returns channel_context merged with stream_id' do
        expected_context = channel_context.merge(stream_id: 'stream-123')
        expect(handler.send(:channel_context)).to eq(expected_context)
      end
    end

    context 'when stream_id is not present' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return(nil)
      end

      it 'returns original channel_context' do
        expect(handler.send(:channel_context)).to eq(channel_context)
      end
    end
  end

  describe '#reference_id' do
    it 'returns formatted reference_id with fs_request_id' do
      expected_id = "TYPING:test-request-123"
      expect(handler.send(:reference_id)).to eq(expected_id)
    end
  end

  describe '#draft_key' do
    it 'returns formatted Redis key' do
      expected_key = "STREAM_ENTITY:123:TYPING:test-request-123"
      expect(handler.send(:draft_key)).to eq(expected_key)
    end
  end

  describe '#stream_id' do
    context 'when Redis returns a value' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return('stream-456')
      end

      it 'returns the stream_id from Redis' do
        expect(handler.send(:stream_id)).to eq('stream-456')
      end
    end

    context 'when Redis returns nil' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return(nil)
      end

      it 'returns nil' do
        expect(handler.send(:stream_id)).to be_nil
      end
    end

    context 'when Redis returns empty string' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return('')
      end

      it 'returns nil' do
        expect(handler.send(:stream_id)).to be_nil
      end
    end
  end

  describe '#clear_stream_id' do
    before do
      # Set initial stream_id
      allow(BaseRedis).to receive(:get_key).and_return('stream-789')
      handler.send(:stream_id) # Call to set the memoized value
    end

    it 'clears the memoized stream_id and removes from Redis' do
      draft_key = handler.send(:draft_key)
      expect(BaseRedis).to receive(:remove_key).with(draft_key)
      handler.send(:clear_stream_id)
      expect(BaseRedis).to receive(:get_key).and_return(nil)
      expect(handler.send(:stream_id)).to be_nil
    end
  end
end
