# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::LoadingIntent, type: :unit do
  def params(scope: 'DM')
    {
      product: 'freshservice',
      advice_callback_url: 'https://example.com/answer_bot/freddy/gchat/intent',
      account_id: 1,
      query_text: 'laptop',
      query_text_locale: 'en',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
      channel_type: 'chat',
      channel_product: 'gchat',
      channel_context: {
        scope: scope,
        user_email: 'requester@example.com',
        channel_unique_id: 'gchat-workspace-123',
        channel_type: 'GCHAT',
        account_id: 1,
        group_id: '1000001738',
        channel_message_id: 'msg-123',
        channel_thread_id: nil,
        event_type: 'message_received'
      },
      responses: [{ intent_type: 'loading', intent_meta: {} }]
    }.with_indifferent_access
  end

  context 'when message was already sent for this loading event' do
    it 'does not enqueue LoadingIntentWorker' do
      allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(true)
      expect(SidekiqWorker).not_to receive(:enqueue)
      expect(described_class.new(params: params).call).to be_nil
    end
  end

  context 'when scope is GROUP and message not yet sent' do
    # Streaming is always-on for gchat (no feature flag), so the typing card is now also
    # streamed in group scope. Final cards posted by downstream intent handlers replace it
    # in place via +Message::Gchat::StreamingMessageHandler#post_or_update_message+.
    it 'enqueues LoadingIntentWorker with gchat params' do
      allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(false)
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::LoadingIntentWorker, params: hash_including(:channel_context))
      described_class.new(params: params(scope: 'GROUP')).call
    end
  end

  context 'when DM scope and message not yet sent' do
    it 'enqueues LoadingIntentWorker with gchat params' do
      allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(false)
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::LoadingIntentWorker, params: hash_including(:channel_context))
      described_class.new(params: params).call
    end

    it 'runs Gchat::LoadingIntentHandler when worker runs inline' do
      Sidekiq::Testing.inline! do
        allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(false)
        expect_any_instance_of(ServiceBot::Gchat::LoadingIntentHandler).to receive(:call).at_least(:once)
        described_class.new(params: params).call
      end
    end
  end

  describe '#message_already_sent? (private)' do
    it 'delegates to LoadingEvent for the channel context' do
      loading_event = instance_double(ServiceBot::LoadingEvent, message_already_sent?: true)
      expect(ServiceBot::LoadingEvent).to receive(:new).with(channel_context: params[:channel_context]).and_return(loading_event)
      expect(described_class.new(params: params).send(:message_already_sent?)).to be true
    end
  end

  describe '#initialize' do
    it 'stores params' do
      p = params
      expect(described_class.new(params: p).instance_variable_get(:@params)).to eq(p)
    end
  end
end
