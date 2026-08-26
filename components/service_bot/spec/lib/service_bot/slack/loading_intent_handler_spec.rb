# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::Slack::LoadingIntentHandler do

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(scope:)
    {
      "product": "freshservice",
      "advice_callback_url": "https://share-srh.freshttl.com/answer_bot/freddyintent",
      "account_id": Account.current.id,
      "query_text": "vpn",
      "query_text_locale": "en",
      "channel_product": "SLACK",
      "channel_context": {
        "channel_unique_id": "ABCD1234",
        "user_email": User.current.email,
        "fs_request_id": "775d6650-70f3-4a1c-a572-06b1f7746aff",
        "user_id": User.current.id,
        "channel_type": "SLACK",
        "channel_id": "12345",
        "channel_thread_id": "1234",
        "group_id": "1234",
        "scope": scope,
        "intent_preferences": {
          "solution_articles_enabled": true,
          "service_items_enabled": true
        }
      },
      "responses": [
        {
          "intent_type": "loading"
        }
      ]
    }.with_indifferent_access
  end

  def expected_dm_response
    { is_markdown: false, body: { "SLACK" => { "text" => I18n.t('integrations.slack_template.wait_a_moment'), "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "_#{I18n.t('integrations.slack_template.wait_a_moment')}_" } }] } }, realm: "slack", realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil, user_email: User.current.email }
  end

  def expected_group_response
    { is_markdown: false, body: { "SLACK" => { "text" => I18n.t('integrations.slack_template.wait_a_moment'), "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "_#{I18n.t('integrations.slack_template.wait_a_moment')}_" } }] } }, realm: "slack", realm_thread_id: '1234', realm_workspace_id: 'ABCD1234', group_id: '1234', reference_id: nil }
  end

  def expected_german_response
    { is_markdown: false, body: { "SLACK" => { "text" => I18n.t('integrations.slack_template.wait_a_moment'), "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "_#{I18n.t('integrations.slack_template.wait_a_moment', locale: :de)}_" } }] } }, realm: "slack", realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil, user_email: User.current.email }
  end

  context 'when summary is already posted' do
    it 'calls Slack handler' do
      allow_any_instance_of(ServiceBot::LoadingEvent).to receive(:message_already_sent?).and_return(true)
      expect(ServiceBot::Slack::LoadingIntentHandler.new( params: params(scope: 'DM') ).call).to be nil
    end
  end

  context 'when summary is not posted' do
    it 'call channel with the delay response for DM scope' do
      loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new( params: params(scope: 'DM') )
      expect(loading_intent_handler.send(:typing_event_payload)).to eq(expected_dm_response)
      loading_intent_handler.call
    end

    it 'call channel with the delay response for Group scope' do
      loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new( params: params(scope: 'GROUP') )
      expect(loading_intent_handler.send(:typing_event_payload)).to eq(expected_group_response)
      loading_intent_handler.call
    end

    it 'returns channel_payload for GROUP scope' do
      loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new( params: params(scope: 'GROUP') )
      payload_result = loading_intent_handler.send(:typing_event_payload)
      expect(payload_result[:group_id]).to eq('1234')
      expect(payload_result[:realm]).to eq('slack')
    end
  end

  context 'when locale is set to German' do
    it 'posts delay response for DM scope in German language' do
      I18n.locale = I18n.default_locale
      add_new_user(@account, { language: 'de' }).make_current
      loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new( params: params(scope: 'DM') )
      loading_intent_handler.call
      expect(loading_intent_handler.send(:typing_event_payload)).to eq(expected_german_response)
    ensure
      I18n.locale = I18n.default_locale
      current_user.update(language: I18n.default_locale.to_s)
    end
  end

  context 'when slack streaming is enabled' do
    before do
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(Rails.logger).to receive(:info)
    end

    it 'enqueues StreamingEventWorker with correct info_hash for DM scope' do
      loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM'))
      loading_intent_handler.call
      expected_info_hash = {
        params: params(scope: 'DM').merge(locale: I18n.locale),
        handler_class: 'ServiceBot::Slack::LoadingIntentHandler',
        sequence: 1,
        retries: 0
      }
      expect(SidekiqWorker).to have_received(:enqueue).with(ServiceBot::StreamingEventWorker, expected_info_hash)
    end

    it 'enqueues StreamingEventWorker with correct info_hash for GROUP scope' do
      loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'GROUP'))
      loading_intent_handler.call
      expected_info_hash = {
        params: params(scope: 'GROUP').merge(locale: I18n.locale),
        handler_class: 'ServiceBot::Slack::LoadingIntentHandler',
        sequence: 1,
        retries: 0
      }
      expect(SidekiqWorker).to have_received(:enqueue).with(ServiceBot::StreamingEventWorker, expected_info_hash)
    end

    it 'does not call post_typing_event' do
      loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM'))
      allow(loading_intent_handler).to receive(:post_typing_event)
      loading_intent_handler.call
      expect(loading_intent_handler).not_to have_received(:post_typing_event)
    end

    describe '#info_hash' do
      it 'returns correct hash for worker' do
        loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM'))
        expected_hash = {
          params: params(scope: 'DM').merge(locale: I18n.locale),
          handler_class: 'ServiceBot::Slack::LoadingIntentHandler',
          sequence: 1,
          retries: 0
        }
        expect(loading_intent_handler.send(:info_hash)).to eq(expected_hash)
      end
    end

    describe '#emit_streaming_event' do
      let(:loading_intent_handler) { ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM')) }
      let(:sequence) { 2 }

      before do
        allow(loading_intent_handler).to receive(:save_epoch)
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: nil))
        allow(ServiceBot::Actions::UpdateMessage).to receive(:new).and_return(double(call: nil))
        allow(loading_intent_handler).to receive(:dm_scope?).and_return(true)
        allow(loading_intent_handler).to receive(:stream_id).and_return('stream_123')
      end

      it 'saves epoch before emitting event' do
        loading_intent_handler.emit_streaming_event(sequence)
        expect(loading_intent_handler).to have_received(:save_epoch)
      end

      it 'sets I18n.locale from params when locale is present' do
        params_with_locale = params(scope: 'DM').merge(locale: :de)
        loading_intent_handler_with_locale = ServiceBot::Slack::LoadingIntentHandler.new(params: params_with_locale)
        allow(loading_intent_handler_with_locale).to receive(:save_epoch)
        allow(loading_intent_handler_with_locale).to receive(:stream_id).and_return(nil)
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: nil))
        original_locale = I18n.locale
        loading_intent_handler_with_locale.emit_streaming_event(sequence)
        expect(I18n.locale).to eq(:de)
        I18n.locale = original_locale
      end

      context 'when in DM scope with stream_id present' do
        it 'calls UpdateMessage for DM with stream_id' do
          update_message_instance = double(call: nil)
          allow(ServiceBot::Actions::UpdateMessage).to receive(:new).and_return(update_message_instance)
          loading_intent_handler.emit_streaming_event(sequence)
          expect(ServiceBot::Actions::UpdateMessage).to have_received(:new)
          expect(update_message_instance).to have_received(:call)
        end
      end

      context 'when in Group scope with stream_id present' do
        it 'calls UpdateMessage for Group with stream_id' do
          loading_intent_handler_group = ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'GROUP'))
          allow(loading_intent_handler_group).to receive(:save_epoch)
          allow(loading_intent_handler_group).to receive(:stream_id).and_return('stream_456')
          update_message_instance = double(call: nil)
          allow(ServiceBot::Actions::UpdateMessage).to receive(:new).and_return(update_message_instance)
          loading_intent_handler_group.emit_streaming_event(sequence)
          expect(ServiceBot::Actions::UpdateMessage).to have_received(:new)
          expect(update_message_instance).to have_received(:call)
        end
      end

      context 'when stream_id is blank' do
        it 'calls PostMessage so the loading message is shown' do
          allow(loading_intent_handler).to receive(:stream_id).and_return(nil)
          post_message_instance = double(call: nil)
          allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_instance)
          loading_intent_handler.emit_streaming_event(1)
          expect(ServiceBot::Actions::PostMessage).to have_received(:new)
          expect(post_message_instance).to have_received(:call)
        end
      end
      context 'when stream_id is present' do
        it 'calls UpdateMessage' do
          allow(loading_intent_handler).to receive(:stream_id).and_return('12345')
          update_message_instance = double(call: nil)
          allow(ServiceBot::Actions::UpdateMessage).to receive(:new).and_return(update_message_instance)
          loading_intent_handler.emit_streaming_event(sequence)
          expect(ServiceBot::Actions::UpdateMessage).to have_received(:new)
          expect(update_message_instance).to have_received(:call)
        end
      end
    end

    describe '#typing_payload with sequence' do
      let(:loading_intent_handler) { ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM')) }
      let(:sequence) { 2 }

      it 'returns correct payload with sequence-specific message' do
        allow(I18n).to receive(:t).with("answer_bot.templates.wait_a_moment_#{sequence}").and_return("Loading step #{sequence}...")
        result = loading_intent_handler.send(:typing_payload, sequence)
        expect(result[:body]["SLACK"]["text"]).to eq("Loading step #{sequence}...")
        expect(result[:body]["SLACK"]["blocks"][0]["text"]["text"]).to eq("_Loading step #{sequence}..._")
      end
    end

    describe '#channel_context' do
      it 'includes streaming-specific fields when streaming is enabled' do
        loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM'))
        context = loading_intent_handler.send(:channel_context)
        expect(context[:realm_workspace_id]).to eq('ABCD1234')
        expect(context[:reference_id]).to eq("TYPING:775d6650-70f3-4a1c-a572-06b1f7746aff")
        expect(context).to have_key(:stream_id)
      end
    end

    describe '#reference_id' do
      it 'returns correct reference ID format' do
        loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM'))
        expected_reference_id = "TYPING:775d6650-70f3-4a1c-a572-06b1f7746aff"
        expect(loading_intent_handler.send(:reference_id)).to eq(expected_reference_id)
      end
    end

    describe '#stream_id' do
      let(:loading_intent_handler) { ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM')) }

      before do
        allow(BaseRedis).to receive(:get_key)
      end

      it 'retrieves stream_id from Redis using draft_key' do
        allow(BaseRedis).to receive(:get_key).and_return('stream_123')
        expect(loading_intent_handler.send(:stream_id)).to eq('stream_123')
        expect(BaseRedis).to have_received(:get_key).with(loading_intent_handler.send(:draft_key))
      end

      it 'returns nil when Redis returns blank value' do
        allow(BaseRedis).to receive(:get_key).and_return('')
        expect(loading_intent_handler.send(:stream_id)).to be_nil
      end
    end

    describe '#draft_key' do
      it 'returns correct Redis key format' do
        loading_intent_handler = ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM'))
        expected_key = Redis::RedisKeys::STREAM_ENTITY % {
          account_id: Account.current.id,
          reference_id: "TYPING:775d6650-70f3-4a1c-a572-06b1f7746aff"
        }
        expect(loading_intent_handler.send(:draft_key)).to eq(expected_key)
      end
    end

    describe '#stream_error?' do
      let(:loading_intent_handler) { ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM')) }

      context 'when stream_id is INVALID_STREAM_ID and sequence > 1' do
        before do
          allow(loading_intent_handler).to receive(:stream_id).and_return(ServiceBot::INVALID_STREAM_ID)
        end

        it 'returns true for sequence 2' do
          expect(loading_intent_handler.stream_error?(2)).to be true
        end

        it 'returns true for sequence 3' do
          expect(loading_intent_handler.stream_error?(3)).to be true
        end

        it 'returns false for sequence 1' do
          expect(loading_intent_handler.stream_error?(1)).to be false
        end
      end

      context 'when stream_id is valid' do
        before do
          allow(loading_intent_handler).to receive(:stream_id).and_return('valid_stream_123')
        end

        it 'returns false for any sequence' do
          expect(loading_intent_handler.stream_error?(1)).to be false
          expect(loading_intent_handler.stream_error?(2)).to be false
          expect(loading_intent_handler.stream_error?(3)).to be false
        end
      end
    end

    describe '#skip_streaming?' do
      let(:loading_intent_handler) { ServiceBot::Slack::LoadingIntentHandler.new(params: params(scope: 'DM')) }

      before do
        allow(loading_intent_handler).to receive(:message_already_sent?).and_return(false)
        allow(loading_intent_handler).to receive(:stream_id).and_return('stream_123')
      end

      context 'when message already sent' do
        before do
          allow(loading_intent_handler).to receive(:message_already_sent?).and_return(true)
        end

        it 'returns true regardless of sequence' do
          expect(loading_intent_handler.skip_streaming?(1)).to be true
          expect(loading_intent_handler.skip_streaming?(2)).to be true
        end

        it 'logs the reason' do
          loading_intent_handler.skip_streaming?(2)
          expect(Rails.logger).to have_received(:info).with("Skipping streaming event for sequence 2 and stream id stream_123 as message already sent or stream_id is blank.")
        end
      end

      context 'when sequence > 1 and stream_id is blank' do
        before do
          allow(loading_intent_handler).to receive(:stream_id).and_return(nil)
        end

        it 'returns true for sequence > 1' do
          expect(loading_intent_handler.skip_streaming?(2)).to be true
          expect(loading_intent_handler.skip_streaming?(3)).to be true
        end

        it 'returns false for sequence 1' do
          expect(loading_intent_handler.skip_streaming?(1)).to be false
        end

        it 'logs the reason for sequence > 1' do
          loading_intent_handler.skip_streaming?(2)
          expect(Rails.logger).to have_received(:info).with("Skipping streaming event for sequence 2 and stream id  as message already sent or stream_id is blank.")
        end
      end

      context 'when conditions are not met for skipping' do
        it 'returns false' do
          expect(loading_intent_handler.skip_streaming?(1)).to be false
          expect(loading_intent_handler.skip_streaming?(2)).to be false
        end

        it 'does not log' do
          loading_intent_handler.skip_streaming?(1)
          expect(Rails.logger).not_to have_received(:info).with(/Skipping streaming event/)
        end
      end
    end
  end
end
