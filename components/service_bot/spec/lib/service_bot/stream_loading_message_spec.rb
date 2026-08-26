# frozen_string_literal: true

require 'spec_helper'
describe ServiceBot::Actions::StreamLoadingMessage, type: :unit do
  let(:channel_context) { { fs_request_id: 'abc-123', user_email: 'xyz@example.com' } }
  let(:params) { { channel_context: channel_context, to: 'user@example.com' } }
  let(:stream_id) { 'stream-xyz' }

  before do
    allow_any_instance_of(ServiceBot::Message::PayloadFactory).to receive(:channel_id).and_return('dummy-channel-id')
    allow(account).to receive(:mee_msteams_streaming?).and_return(true)
  end

  describe '#call' do
    subject(:handler) { described_class.new(params: params, sequence: sequence, stream_id: stream_id) }
    let(:sequence) { 1 }
    let(:post_message_double) { double('PostMessage') }

    it 'calls PostMessage with the streaming payload' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(post_message_double)
      expect(post_message_double).to receive(:call)

      handler.call
    end

    it 'passes the correct payload to PostMessage' do
      expected_payload = handler.send(:streaming_payload)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(post_message_double)
      allow(post_message_double).to receive(:call)

      handler.call
    end

    context 'when locale is provided in params' do
      let(:params) { { channel_context: channel_context, to: 'user@example.com', locale: 'es' } }

      it 'sets I18n.locale to the provided locale' do
        original_locale = I18n.locale
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
        allow(post_message_double).to receive(:call)

        handler.call

        expect(I18n.locale).to eq(:es)
        # Reset locale to avoid affecting other tests
        I18n.locale = original_locale
      end
    end

    context 'when locale is not provided in params' do
      let(:params) { { channel_context: channel_context, to: 'user@example.com' } }

      it 'does not change I18n.locale' do
        original_locale = I18n.locale
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
        allow(post_message_double).to receive(:call)

        handler.call

        expect(I18n.locale).to eq(original_locale)
      end
    end
  end

  describe '#streaming_payload' do
    subject(:handler) { described_class.new(params: params, sequence: sequence, stream_id: stream_id) }

    context 'when sequence is 1' do
      let(:sequence) { 1 }

      it 'generates payload without stream_id' do
        payload = handler.send(:streaming_payload)
        ms_teams = (payload[:body][:MS_TEAMS] || {}).with_indifferent_access
        expect(ms_teams[:text]).to include(I18n.t("answer_bot.templates.wait_a_moment_1"))
        expect(ms_teams).not_to have_key(:stream_id)
        expect(ms_teams[:entities][0][:streamSequence]).to eq(1)
      end
    end

    context 'when sequence is 2' do
      let(:sequence) { 2 }

      it 'generates payload with stream_id' do
        payload = handler.send(:streaming_payload)
        ms_teams = (payload[:body][:MS_TEAMS] || {}).with_indifferent_access
        expect(ms_teams[:text]).to include(I18n.t("answer_bot.templates.wait_a_moment_2"))
        expect(ms_teams[:entities][0][:streamId]).to eq(stream_id)
        expect(ms_teams[:entities][0][:streamSequence]).to eq(2)
      end
    end
  end
end
