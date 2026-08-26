# frozen_string_literal: true

require 'spec_helper'
require_relative '../smalltalk_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent::Dm do
  include SmalltalkIntentPayloadHelper

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
  end

  context 'when smalltalk intent is received from freddy' do
    context 'and account is not msteams v2' do
      before do
        allow(Account.current).to receive(:msteams_v2_account?).and_return(false)
      end
      it 'posts message using v1' do
        expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
        intent = described_class.new(params: payload)
        payload_result = intent.send(:v1_payload)
        intent.call
        resp_values = payload_result.dig(:message, :content)
        expect(resp_values.dig(:text)).to eq('Hello')
        expect(resp_values.dig(:type)).to eq('TEXT')
      end
    end

    context 'and account is msteams v2' do
      before do
        allow(Account.current).to receive(:msteams_v2_account?).and_return(true)
      end
      it 'posts message using v2' do
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        intent = described_class.new(params: payload)
        payload_result = intent.send(:v2_payload)
        intent.call
        expect(payload_result.dig(:body, 'MS_TEAMS', 'card_info', 'body', 0, 'items', 0, 'text')).to eq('Hello')
      end

      it 'posts streaming payload when stream_id is present' do
        allow(account).to receive(:mee_msteams_streaming?).and_return(true)
        intent = described_class.new(params: payload)
        allow(intent).to receive(:valid_stream_id).and_return('stream_123')
        expect_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_streaming_payload).and_call_original
        intent.call
      end

      it 'posts DM payload when stream_id is not present' do
        allow(account).to receive(:mee_msteams_streaming?).and_return(true)
        intent = described_class.new(params: payload)
        allow(intent).to receive(:valid_stream_id).and_return(nil)
        expect_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_call_original
        intent.call
      end
    end
  end

  describe '#v2_payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params) }

    before do
      allow(handler).to receive(:message).and_return('message')
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:v2_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:v2_payload)).to eq(:dm_payload_result)
      end
    end
  end
end
