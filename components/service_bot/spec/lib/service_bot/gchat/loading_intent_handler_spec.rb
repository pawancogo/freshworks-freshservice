# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::LoadingIntentHandler, type: :unit do
  let(:channel_context) do
    {
      scope: 'DM',
      channel_type: 'GCHAT',
      user_email: 'agent@example.com',
      channel_id: 7_839_866_231_326_600_794,
      channel_unique_id: 'spaces/AAAAxxxxxxx',
      channel_message_id: 'msg_1',
      channel_thread_id: nil,
      fs_request_id: 'req-uuid-1234'
    }
  end

  let(:params) do
    {
      channel_context: channel_context,
      conversation_id: 'conv-abc'
    }.with_indifferent_access
  end

  subject(:handler) { described_class.new(params: params) }

  let(:loading_event_double) do
    instance_double(ServiceBot::LoadingEvent, message_already_sent?: false, save_epoch: true)
  end

  let(:post_message_double) { instance_double(ServiceBot::Actions::PostMessage, call: true) }
  let(:update_message_double) { instance_double(ServiceBot::Actions::UpdateMessage, call: true) }

  before do
    allow(Account).to receive(:current).and_return(double(id: 1))
    allow(ServiceBot::LoadingEvent).to receive(:new).and_return(loading_event_double)
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
    allow(ServiceBot::Actions::UpdateMessage).to receive(:new).and_return(update_message_double)
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
      double('PayloadFactory', dm_payload: { dm: true }, channel_payload: { channel: true })
    )
    allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
    allow(BaseRedis).to receive(:get_key).and_return(nil)
  end

  describe '#initialize' do
    it 'stores the realm_workspace_id derived from channel_unique_id' do
      expect(handler.instance_variable_get(:@realm_workspace_id)).to eq('spaces/AAAAxxxxxxx')
    end
  end

  describe '#call' do
    it 'sets locale and enqueues StreamingEventWorker at sequence 1' do
      expect(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::StreamingEventWorker,
        hash_including(
          handler_class: described_class.name,
          sequence: 1,
          retries: 0
        )
      )
      handler.call
    end
  end

  describe '#total_sequences' do
    # Product ships 4 pulses for gchat per mocks; slack/msteams keep 5 via global default.
    it 'returns the gchat-specific TYPING_EVENTS_COUNT constant' do
      expect(handler.total_sequences).to eq(ServiceBot::TYPING_EVENTS_COUNT_GCHAT)
    end
  end

  describe '#emit_streaming_event' do
    context 'on the first sequence (no stream_id cached yet)' do
      it 'saves the typing epoch and POSTs the typing card' do
        expect(loading_event_double).to receive(:save_epoch)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { dm: true }).and_return(post_message_double)
        expect(post_message_double).to receive(:call)
        handler.emit_streaming_event(1)
      end
    end

    context 'on subsequent sequences (stream_id cached from MESSAGE_DELIVERED)' do
      before { allow(BaseRedis).to receive(:get_key).and_return('space-1.msg-1') }

      it 'UPDATEs the existing typing card in place' do
        expect(ServiceBot::Actions::UpdateMessage).to receive(:new).with(payload: { dm: true }).and_return(update_message_double)
        expect(update_message_double).to receive(:call)
        handler.emit_streaming_event(2)
      end
    end

    context 'when FreshConnect raises' do
      it 'swallows the error and logs it (so later sequences still fire)' do
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_raise(StandardError, 'boom')
        expect(Rails.logger).to receive(:error).with(/Failed to emit gchat streaming event at sequence 1: boom/)
        expect { handler.emit_streaming_event(1) }.not_to raise_error
      end
    end

    # Locks in handler line 21: the worker re-hydrates +I18n.locale+ from the
    # cached params on every typing pulse. Without this, the typing card after
    # sequence 1 falls back to the Sidekiq worker's default locale (English)
    # even though +#call+ ran under a non-English account locale.
    context 'when params carry an explicit :locale (Sidekiq worker re-hydration)' do
      let(:params) do
        {
          channel_context: channel_context,
          conversation_id: 'conv-abc',
          locale: :de
        }.with_indifferent_access
      end

      it 'sets I18n.locale before building the typing payload' do
        original = I18n.locale
        begin
          allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do
            # Captured *during* payload construction so we know the locale was
            # set before the I18n.t lookups inside typing_message_params.
            expect(I18n.locale).to eq(:de)
            double('PayloadFactory', dm_payload: { dm: true }, channel_payload: { channel: true })
          end
          handler.emit_streaming_event(1)
        ensure
          I18n.locale = original
        end
      end
    end

    context 'when params do not carry :locale' do
      it 'leaves I18n.locale untouched' do
        original = I18n.locale
        begin
          I18n.locale = :en
          handler.emit_streaming_event(1)
          expect(I18n.locale).to eq(:en)
        ensure
          I18n.locale = original
        end
      end
    end

    context 'in GROUP scope' do
      let(:channel_context) { super().merge(scope: 'GROUP') }

      it 'uses channel_payload for the typing card' do
        # Because the final-answer handler also uses post_or_update_message for group, the
        # typing card must be posted to the channel (not dm) so FreshConnect anchors it there.
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { channel: true })
        handler.emit_streaming_event(1)
      end
    end
  end

  describe '#skip_streaming?' do
    it 'skips when the final message was already sent' do
      allow(loading_event_double).to receive(:message_already_sent?).and_return(true)
      expect(handler.skip_streaming?(1)).to be true
    end

    it 'skips when we are past sequence 1 and still have no stream_id (MESSAGE_DELIVERED missing)' do
      allow(BaseRedis).to receive(:get_key).and_return(nil)
      expect(handler.skip_streaming?(2)).to be true
    end

    it 'does not skip on sequence 1 even without a stream_id — that first POST is what SEEDS the id' do
      allow(BaseRedis).to receive(:get_key).and_return(nil)
      expect(handler.skip_streaming?(1)).to be false
    end
  end

  describe '#stream_error?' do
    it 'flags an error when the stream id is poisoned (MESSAGE_FAILURE cached INVALID)' do
      allow(BaseRedis).to receive(:get_key).and_return(ServiceBot::INVALID_STREAM_ID)
      expect(handler.stream_error?(2)).to be true
    end

    it 'does not flag sequence 1 as an error (initial POST uses no stream id)' do
      allow(BaseRedis).to receive(:get_key).and_return(ServiceBot::INVALID_STREAM_ID)
      expect(handler.stream_error?(1)).to be false
    end
  end

  describe '#reference_id' do
    it 'keys on fs_request_id so MESSAGE_DELIVERED can correlate the typing card' do
      expect(handler.reference_id).to eq('TYPING:req-uuid-1234')
    end
  end

  describe '#channel_context' do
    it 'merges realm_workspace_id, reference_id, and the current stream_id into the context' do
      ctx = handler.channel_context
      expect(ctx[:realm_workspace_id]).to eq('spaces/AAAAxxxxxxx')
      expect(ctx[:reference_id]).to eq('TYPING:req-uuid-1234')
    end
  end

  describe '#typing_message_params' do
    it 'picks the generic gchat wait_a_moment_<n> copy for each sequence' do
      params = handler.typing_message_params(2)
      expect(params).to have_key(:message)
      expect(params).to have_key(:notification_text)
      expect(params[:message]).to eq(params[:notification_text])
    end
  end

  describe '#info_hash' do
    it 'packs params + handler metadata for StreamingEventWorker' do
      info = handler.info_hash
      expect(info[:handler_class]).to eq(described_class.name)
      expect(info[:sequence]).to eq(1)
      expect(info[:retries]).to eq(0)
    end
  end
end
