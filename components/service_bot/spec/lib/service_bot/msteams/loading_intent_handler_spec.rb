# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::Msteams::LoadingIntentHandler do
  let(:account) { instance_double(Account, id: 42, msteams_v2_account?: true, mee_msteams_streaming?: false, mee_msteams_copilot_dm?: false) }
  let(:channel_context) { { fs_request_id: 'abc-123', user_email: 'user@example.com' } }
  let(:params) { { channel_context: channel_context, to: 'sample@freshservice.com' }.with_indifferent_access }
  let(:handler) { described_class.new(params: params) }

  let(:loading_event) { instance_double(ServiceBot::LoadingEvent, message_already_sent?: false, save_epoch: nil) }
  let(:post_message_action_v1) { instance_double(ServiceBot::Actions::V1::PostMessage, call: nil) }
  let(:stream_loading_message_action) { instance_double(ServiceBot::Actions::StreamLoadingMessage, call: nil) }
  let(:payload_factory) { instance_double(ServiceBot::Message::PayloadFactory, call: { payload: 'test' }) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
    allow(ServiceBot::LoadingEvent).to receive(:new).with(channel_context: channel_context).and_return(loading_event)
    allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(post_message_action_v1)
    allow(ServiceBot::Actions::StreamLoadingMessage).to receive(:new).and_return(stream_loading_message_action)
    allow(ServiceBot::Message::PayloadFactory).to receive(:new).and_return(payload_factory)
    allow(SidekiqWorker).to receive(:enqueue)
    allow(BaseRedis).to receive(:get_key).and_return('stream-xyz')
    allow(I18n).to receive(:t).with('integrations.slack_template.wait_a_moment').and_return('Please wait a moment')
    allow(I18n).to receive(:t).with('answer_bot.templates.wait_a_moment_1').and_return('Please wait 1')
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#initialize' do
    it 'initializes with params converted to indifferent access' do
      new_handler = described_class.new(params: { test: 'value' })
      expect(new_handler.instance_variable_get(:@params)).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end
  end

  describe '#call' do
    context 'when msteams_v2_account? is false' do
      before { allow(account).to receive(:msteams_v2_account?).and_return(false) }

      it 'does not set locale' do
        handler.call
        expect(Helpdesk::Utils::LocaleMethods).not_to have_received(:set_locale)
      end
    end

    context 'when msteams_v2_account? is true' do
      before { allow(account).to receive(:msteams_v2_account?).and_return(true) }

      it 'sets locale' do
        handler.call
        expect(Helpdesk::Utils::LocaleMethods).to have_received(:set_locale)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before { allow(account).to receive(:mee_msteams_streaming?).and_return(false) }

      it 'calls post_typing_event' do
        expect(handler).to receive(:post_typing_event)
        handler.call
      end

      it 'does not enqueue streaming worker' do
        handler.call
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end

    context 'when mee_msteams_streaming? is true' do
      before { allow(account).to receive(:mee_msteams_streaming?).and_return(true) }

      it 'enqueues streaming worker with correct parameters' do
        expected_info = { params: params.merge(locale: I18n.locale), handler_class: 'ServiceBot::Msteams::LoadingIntentHandler', sequence: 1, retries: 0 }
        handler.call
        expect(SidekiqWorker).to have_received(:enqueue).with(ServiceBot::StreamingEventWorker, expected_info)
      end

      it 'does not call post_typing_event' do
        expect(handler).not_to receive(:post_typing_event)
        handler.call
      end
    end
  end

  describe '#post_typing_event' do
    context 'when message already sent' do
      before { allow(loading_event).to receive(:message_already_sent?).and_return(true) }

      it 'returns early without posting' do
        expect(handler).not_to receive(:save_epoch)
        expect(handler).not_to receive(:post_typing_event_to_dm)
        handler.post_typing_event
      end
    end

    context 'when message not already sent' do
      before { allow(loading_event).to receive(:message_already_sent?).and_return(false) }

      it 'saves epoch and posts typing event' do
        expect(handler).to receive(:save_epoch).ordered
        expect(handler).to receive(:post_typing_event_to_dm).ordered
        handler.post_typing_event
      end
    end
  end

  describe '#message_already_sent?' do
    it 'delegates to loading_event' do
      allow(loading_event).to receive(:message_already_sent?).and_return(true)
      expect(handler.message_already_sent?).to be true
      expect(loading_event).to have_received(:message_already_sent?)
    end
  end

  describe '#save_epoch' do
    it 'delegates to loading_event' do
      handler.save_epoch
      expect(loading_event).to have_received(:save_epoch)
    end
  end

  describe '#post_typing_event_to_dm' do
    it 'creates and calls V1 PostMessage action with correct payload' do
      expected_payload = { payload: 'test' }
      allow(handler).to receive(:typing_event_payload).and_return(expected_payload)
      handler.post_typing_event_to_dm
      expect(ServiceBot::Actions::V1::PostMessage).to have_received(:new).with(payload: expected_payload)
      expect(post_message_action_v1).to have_received(:call)
    end

    context 'when copilot dm is enabled' do
      let(:copilot_context) { channel_context.merge(ext_conversation_type: 'groupChat', ext_conversation_id: '19:abc@thread.v2') }
      let(:copilot_params) { { channel_context: copilot_context }.with_indifferent_access }
      let(:copilot_handler) { described_class.new(params: copilot_params) }
      let(:post_message_action) { instance_double(ServiceBot::Actions::PostMessage, call: nil) }

      before do
        allow(account).to receive(:mee_msteams_copilot_dm?).and_return(true)
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_action)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: {}))
        allow(ServiceBot::LoadingEvent).to receive(:new).with(channel_context: copilot_context).and_return(loading_event)
      end

      it 'uses PostMessage (ext-messages) instead of V1::PostMessage' do
        copilot_handler.post_typing_event_to_dm
        expect(ServiceBot::Actions::PostMessage).to have_received(:new)
        expect(post_message_action).to have_received(:call)
      end
    end
  end

  describe '#loading_event' do
    it 'memoizes loading event' do
      first_call = handler.loading_event
      second_call = handler.loading_event
      expect(first_call).to eq(second_call)
      expect(ServiceBot::LoadingEvent).to have_received(:new).once
    end

    it 'creates loading event with correct channel context' do
      handler.loading_event
      expect(ServiceBot::LoadingEvent).to have_received(:new).with(channel_context: channel_context)
    end
  end

  describe '#typing_event_payload' do
    it 'creates payload factory with correct parameters' do
      expected_values = '_Please wait a moment_'
      expected_to = 'user@example.com'
      handler.typing_event_payload
      expect(ServiceBot::Message::PayloadFactory).to have_received(:new).with(
        values: expected_values,
        type: :text,
        to: expected_to,
        params: params
      )
      expect(payload_factory).to have_received(:call)
    end
  end

  describe '#emit_streaming_event' do
    let(:sequence) { 2 }

    it 'saves epoch and creates StreamLoadingMessage action' do
      expect(handler).to receive(:save_epoch).ordered
      expect(ServiceBot::Actions::StreamLoadingMessage).to receive(:new).with(
        params: params,
        sequence: sequence,
        stream_id: 'stream-xyz'
      ).ordered.and_return(stream_loading_message_action)
      handler.emit_streaming_event(sequence)
      expect(stream_loading_message_action).to have_received(:call)
    end

    context 'when exception occurs' do
      let(:error) { StandardError.new('Test error') }

      before do
        allow(handler).to receive(:save_epoch)
        allow(ServiceBot::Actions::StreamLoadingMessage).to receive(:new).and_raise(error)
      end

      it 'logs the error' do
        handler.emit_streaming_event(sequence)
        expect(Rails.logger).to have_received(:error).with("Failed to emit streaming event at sequence #{sequence}: Test error")
      end
    end
  end

  describe '#stream_error?' do
    let(:sequence) { 2 }

    context 'when stream_id is INVALID and sequence > 1' do
      before { allow(BaseRedis).to receive(:get_key).and_return(ServiceBot::INVALID_STREAM_ID) }

      it 'returns true' do
        expect(handler.stream_error?(sequence)).to be true
      end
    end

    context 'when stream_id is valid' do
      before { allow(BaseRedis).to receive(:get_key).and_return('valid-stream') }

      it 'returns false' do
        expect(handler.stream_error?(sequence)).to be false
      end
    end

    context 'when sequence is 1' do
      let(:sequence) { 1 }
      before { allow(BaseRedis).to receive(:get_key).and_return(ServiceBot::INVALID_STREAM_ID) }

      it 'returns false' do
        expect(handler.stream_error?(sequence)).to be false
      end
    end
  end

  describe '#stream_id' do
    it 'gets stream id from Redis using draft_key' do
      expected_key = Redis::RedisKeys::STREAM_ENTITY % { account_id: 42, reference_id: 'TYPING:abc-123' }
      allow(BaseRedis).to receive(:get_key).with(expected_key).and_return('stream-xyz')
      result = handler.stream_id
      expect(result).to eq('stream-xyz')
      expect(BaseRedis).to have_received(:get_key).with(expected_key)
    end

    context 'when BaseRedis returns nil' do
      before { allow(BaseRedis).to receive(:get_key).and_return(nil) }

      it 'returns nil' do
        expect(handler.stream_id).to be_nil
      end
    end

    context 'when BaseRedis returns empty string' do
      before { allow(BaseRedis).to receive(:get_key).and_return('') }

      it 'returns nil' do
        expect(handler.stream_id).to be_nil
      end
    end
  end

  describe '#draft_key' do
    it 'builds the correct redis key' do
      expected_key = Redis::RedisKeys::STREAM_ENTITY % { account_id: 42, reference_id: 'TYPING:abc-123' }
      expect(handler.send(:draft_key)).to eq(expected_key)
    end
  end

  describe '#skip_streaming?' do
    let(:sequence) { 2 }

    context 'when message already sent' do
      before { allow(loading_event).to receive(:message_already_sent?).and_return(true) }

      it 'returns true and logs info' do
        expect(handler.skip_streaming?(sequence)).to be true
        expect(Rails.logger).to have_received(:info).with(
          "Skipping streaming event for sequence #{sequence} and stream id stream-xyz as message already sent or stream_id is blank."
        )
      end
    end

    context 'when sequence > 1 and stream_id is blank' do
      before do
        allow(loading_event).to receive(:message_already_sent?).and_return(false)
        allow(BaseRedis).to receive(:get_key).and_return('')
      end

      it 'returns true and logs info' do
        expect(handler.skip_streaming?(sequence)).to be true
        expect(Rails.logger).to have_received(:info)
      end
    end

    context 'when sequence is 1' do
      let(:sequence) { 1 }
      before do
        allow(loading_event).to receive(:message_already_sent?).and_return(false)
        allow(BaseRedis).to receive(:get_key).and_return('')
      end

      it 'returns false and does not log' do
        expect(handler.skip_streaming?(sequence)).to be false
        expect(Rails.logger).not_to have_received(:info)
      end
    end

    context 'when message not sent and stream_id is present' do
      before do
        allow(loading_event).to receive(:message_already_sent?).and_return(false)
        allow(BaseRedis).to receive(:get_key).and_return('valid-stream')
      end

      it 'returns false and does not log' do
        expect(handler.skip_streaming?(sequence)).to be false
        expect(Rails.logger).not_to have_received(:info)
      end
    end
  end
end
