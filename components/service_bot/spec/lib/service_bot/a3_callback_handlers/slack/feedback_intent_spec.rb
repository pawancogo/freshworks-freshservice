# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::FeedbackIntent, type: :unit do
  let(:base_message) do
    {
      message_content: { content: 'Assistant says hello' },
      reply_contents: []
    }
  end

  let(:params) do
    {
      product_ticket_id: 'pt-99',
      intent_params: {
        messages: [base_message]
      },
      metadata: {
        channel_context: {
          scope: 'GROUP',
          markdown_text: '<@U123> reset my password',
          conversation_id: 'conv-1',
          channel_unique_id: 'W1',
          group_id: 'G1',
          event_type: 'message_received'
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(Account.current).to receive(:virtual_agent_v3?).and_return(false)
    allow(Account.current).to receive(:mee_agent_live_handover?).and_return(false)
  end

  describe '#call / post_feedback_controls' do
    it 'applies a 1-second delay before deciding DM/group feedback path' do
      intent = described_class.new(params: params)
      allow(intent).to receive(:dm_scope?).and_return(true)
      allow(intent).to receive(:post_dm_feedback)

      expect(intent).to receive(:sleep).with(1).ordered
      expect(intent).to receive(:post_dm_feedback).ordered

      intent.call
    end

    it 'posts ephemeral channel feedback when scope is group (non-DM)' do
      post_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, channel_ephemeral_payload: { x: 1 })

      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      expect(ServiceBot::Actions::PostMessage).to receive(:new)
        .with(payload: { x: 1 }).and_return(post_double)

      described_class.new(params: params).call
    end

    context 'when scope is DM' do
      let(:params) do
        super().deep_dup.tap do |h|
          h[:metadata][:channel_context][:scope] = 'DM'
        end.with_indifferent_access
      end

      it 'posts DM feedback via PostMessage when DM streaming is off' do
        allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
        allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
        post_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
        factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: { dm: true })

        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        expect(ServiceBot::Actions::PostMessage).to receive(:new)
          .with(payload: { dm: true }).and_return(post_double)

        described_class.new(params: params).call
      end

      it 'uses streaming path when mee_slack_streaming is enabled' do
        allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
        allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
        factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: { dm: true })
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)

        intent = described_class.new(params: params)
        expect(intent).to receive(:post_or_update_message).with({ dm: true })

        intent.call
      end
    end

    context 'when scope is GROUP and context switched' do
      it 'posts feedback controls in DM thread when dm_thread_id exists in context-switch data' do
        factory = instance_double(
          ServiceBot::Actions::MessagePayloadFactory,
          dm_payload: { 'dm' => true, 'realm_thread_id' => nil },
          channel_ephemeral_payload: { x: 1 }
        )
        post_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        allow(BaseRedis).to receive(:key_exists?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return({ dm_thread_id: 'dm-thread-1' }.to_json)

        intent = described_class.new(params: params)
        allow(intent).to receive(:stream_id).and_return(nil)

        expect(ServiceBot::Actions::PostMessage).to receive(:new)
          .with(payload: hash_including('dm' => true, 'realm_thread_id' => 'dm-thread-1'))
          .and_return(post_double)

        intent.call
      end

      it 'falls back to group ephemeral feedback when dm_thread_id is missing in context-switch data' do
        factory = instance_double(
          ServiceBot::Actions::MessagePayloadFactory,
          dm_payload: { 'dm' => true, 'realm_thread_id' => nil },
          channel_ephemeral_payload: { x: 1 }
        )
        post_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        allow(BaseRedis).to receive(:key_exists?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return({ dm_thread_id: nil }.to_json)

        intent = described_class.new(params: params)
        allow(intent).to receive(:stream_id).and_return(nil)

        expect(ServiceBot::Actions::PostMessage).to receive(:new)
          .with(payload: { x: 1 })
          .and_return(post_double)

        intent.call
      end
    end
  end

  describe '#feedback_template_params (via rendering inputs)' do
    it 'uses channel markdown_text for query_text, not A3 message_content' do
      intent = described_class.new(params: params)
      tpl = intent.send(:feedback_template_params)
      expect(tpl[:query_text]).to eq('<@U123> reset my password')
      expect(tpl[:query_text]).not_to eq('Assistant says hello')
    end
  end

  describe '#context_switch_data' do
    it 'returns empty hash when redis returns nil (no JSON parse)' do
      key = Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: 'conv-1' }
      allow(BaseRedis).to receive(:get_key).with(key).and_return(nil)

      intent = described_class.new(params: params)
      expect(intent.send(:context_switch_data)).to eq({})
    end
  end

  describe '#quick_reply_payload' do
    let(:params) do
      super().deep_dup.tap do |h|
        h[:intent_params][:messages][0] = base_message.merge(
          reply_contents: [
            {
              type: 'button_options',
              data: {
                sections: [
                  { contents: [{ payload: { uuid: 'trace-uuid-9', k: 'v' } }] }
                ]
              }
            }
          ]
        )
      end.with_indifferent_access
    end

    it 'extracts first button_options payload (flatten sections.contents)' do
      qp = described_class.new(params: params).send(:quick_reply_payload)
      expect(qp[:uuid]).to eq('trace-uuid-9')
    end

    it 'returns empty indifferent hash when no button_options block is present' do
      minimal_params = {
        product_ticket_id: 'pt-99',
        intent_params: { messages: [base_message] },
        metadata: { channel_context: { conversation_id: 'conv-1' } }
      }.with_indifferent_access
      intent = described_class.new(params: minimal_params)
      expect(intent.send(:quick_reply_payload)).to eq({}.with_indifferent_access)
    end

    it 'falls back to empty hash when first section content has no payload' do
      minimal_params = {
        product_ticket_id: 'pt-99',
        intent_params: {
          messages: [
            base_message.merge(
              reply_contents: [
                {
                  type: 'button_options',
                  data: { sections: [{ contents: [{ label: 'Yes' }] }] }
                }
              ]
            )
          ]
        },
        metadata: { channel_context: {} }
      }.with_indifferent_access
      intent = described_class.new(params: minimal_params)
      expect(intent.send(:quick_reply_payload)).to eq({}.with_indifferent_access)
    end

    it 'returns empty payload when button_options has no contents (first is nil; line 84)' do
      minimal_params = {
        product_ticket_id: 'pt-99',
        intent_params: {
          messages: [
            base_message.merge(
              reply_contents: [
                {
                  type: 'button_options',
                  data: { sections: [{ contents: [] }] }
                }
              ]
            )
          ]
        },
        metadata: { channel_context: {} }
      }.with_indifferent_access
      intent = described_class.new(params: minimal_params)
      expect(intent.send(:quick_reply_payload)).to eq({}.with_indifferent_access)
    end

    it 'memoizes quick_reply_payload so repeat calls reuse the parsed payload' do
      intent = described_class.new(params: params)
      first = intent.send(:quick_reply_payload)
      second = intent.send(:quick_reply_payload)
      expect(second).to equal(first)
    end
  end
end
