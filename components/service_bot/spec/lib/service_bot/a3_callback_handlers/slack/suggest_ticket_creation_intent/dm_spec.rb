# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::SuggestTicketCreationIntent::Dm, type: :unit do
  let(:params) do
    {
      intent_params: { messages: [{ message_content: { content: 'reason text' } }] },
      message: 'derived message',
      metadata: {
        channel_context: {
          group_id: 'G1',
          message_id: 'm99',
          markdown_text: 'q',
          channel_unique_id: 'UQ'
        }
      }
    }.with_indifferent_access
  end

  let(:account) { instance_double(Account, id: 1) }

  before do
    allow(account).to receive(:to_s).and_return('1')
    allow(Account).to receive(:current).and_return(account)
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double(dm_payload: { r: 1 }))
  end

  it 'posts suggest-ticket copy and raise_a_ticket button when mee_slack_streaming and chat_ai_agent_studio are off' do
    allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
    post_double = double(call: true)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { r: 1 }).twice.and_return(post_double)

    described_class.new(params: params).call
  end

  it 'streams suggest-ticket copy and raise_a_ticket button when mee_slack_streaming is on' do
    allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
    intent = described_class.new(params: params)
    expect(intent).to receive(:post_or_update_message).with({ r: 1 }).twice

    intent.call
  end

  it 'streams suggest-ticket copy and raise_a_ticket button when only chat_ai_agent_studio is enabled' do
    allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
    allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
    intent = described_class.new(params: params)
    expect(intent).to receive(:post_or_update_message).with({ r: 1 }).twice

    intent.call
  end

  describe '#template_params' do
    it 'includes group, thread, trace, query, conversation, and channel identifiers' do
      full_params = {
        product_ticket_id: 'root-ticket',
        intent_params: { messages: [{ message_content: { content: 'reason text' } }] },
        metadata: {
          channel_context: {
            scope: 'GROUP',
            group_id: 'G9',
            message_id: 'm-root',
            markdown_text: 'user typed this',
            channel_unique_id: 'W-work',
            conversation_id: 'conv-primary',
            channel_thread_id: 'th-1',
            channel_message_id: 'cm-1'
          }
        }
      }.with_indifferent_access

      tpl = described_class.new(params: full_params).send(:template_params)

      expect(tpl[:group_id]).to eq('G9')
      expect(tpl[:parent_thread_id]).to eq('th-1')
      expect(tpl[:trace_id]).to eq('m-root')
      expect(tpl[:query_text]).to eq('user typed this')
      expect(tpl[:conversation_id]).to eq('conv-primary')
      expect(tpl[:channel_unique_id]).to eq('W-work')
    end

    it 'nil-fills group_id, trace_id, channel_unique_id when metadata omits them' do
      minimal = {
        product_ticket_id: 'pt-only',
        intent_params: { messages: [{ message_content: { content: 'reason' } }] },
        metadata: {
          channel_context: {
            markdown_text: 'hello',
            dm_thread_id: 'dm-thread-1'
          }
        }
      }.with_indifferent_access

      tpl = described_class.new(params: minimal).send(:template_params)

      expect(tpl[:group_id]).to be_nil
      expect(tpl[:trace_id]).to be_nil
      expect(tpl[:channel_unique_id]).to be_nil
      expect(tpl[:parent_thread_id]).to eq('dm-thread-1')
      expect(tpl[:conversation_id]).to eq('pt-only')
      expect(tpl[:query_text]).to eq('hello')
    end

    it 'nil-fills group_id, trace_id, and channel_unique_id when channel_context is nil' do
      p = {
        product_ticket_id: 'ct-nil',
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: { channel_context: nil }
      }.with_indifferent_access

      tpl = described_class.new(params: p).send(:template_params)

      expect(tpl[:group_id]).to be_nil
      expect(tpl[:trace_id]).to be_nil
      expect(tpl[:channel_unique_id]).to be_nil
    end

    it 'falls back to VA scope-switch Redis when metadata omits group_id' do
      parent_ticket_id = 'parent-conv-uuid'
      redis_key = Redis::RedisKeys::VA_SCOPE_SWITCH % {
        account_id: Account.current,
        conversation_id: parent_ticket_id
      }
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return({ group_id: 'G-from-redis' }.to_json)

      p = {
        product_ticket_id: 'dm-ticket',
        intent_params: { messages: [{ message_content: { content: 'x' } }] },
        metadata: {
          parent_tenant_ticket_id: parent_ticket_id,
          channel_context: { markdown_text: 'hello' }
        }
      }.with_indifferent_access

      tpl = described_class.new(params: p).send(:template_params)

      expect(tpl[:group_id]).to eq('G-from-redis')
    end
  end

  describe '#group_id' do
    it 'reads group_id from parsed scope-switch Redis payload when metadata has no group_id' do
      parent_ticket_id = 'parent-conv-uuid'
      redis_key = Redis::RedisKeys::VA_SCOPE_SWITCH % {
        account_id: Account.current,
        conversation_id: parent_ticket_id
      }
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return({ group_id: 'G-from-redis' }.to_json)

      result = described_class.new(
        params: {
          metadata: {
            parent_tenant_ticket_id: parent_ticket_id,
            channel_context: { markdown_text: 'hello' }
          }
        }.with_indifferent_access
      ).send(:group_id)

      expect(result).to eq('G-from-redis')
    end

    it 'prefers metadata group_id over scope-switch Redis' do
      expect(BaseRedis).not_to receive(:get_key)

      result = described_class.new(
        params: {
          metadata: {
            parent_tenant_ticket_id: 'parent-conv-uuid',
            channel_context: { group_id: 'G-metadata', markdown_text: 'hello' }
          }
        }.with_indifferent_access
      ).send(:group_id)

      expect(result).to eq('G-metadata')
    end
  end

  describe '#scope_switch_group_id' do
    it 'returns nil when Redis has no scope-switch payload' do
      allow(BaseRedis).to receive(:get_key).and_return(nil)

      result = described_class.new(
        params: {
          metadata: { parent_tenant_ticket_id: 'parent-1', channel_context: {} }
        }.with_indifferent_access
      ).send(:scope_switch_group_id)

      expect(result).to be_nil
    end

    it 'returns group_id from parsed Redis scope-switch payload' do
      parent_ticket_id = 'parent-conv-uuid'
      redis_key = Redis::RedisKeys::VA_SCOPE_SWITCH % {
        account_id: Account.current,
        conversation_id: parent_ticket_id
      }
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return({ group_id: 'G-from-redis' }.to_json)

      result = described_class.new(
        params: {
          metadata: { parent_tenant_ticket_id: parent_ticket_id, channel_context: {} }
        }.with_indifferent_access
      ).send(:scope_switch_group_id)

      expect(result).to eq('G-from-redis')
    end

    it 'returns nil when Redis scope-switch payload is invalid JSON' do
      parent_ticket_id = 'parent-invalid-json'
      redis_key = Redis::RedisKeys::VA_SCOPE_SWITCH % {
        account_id: Account.current,
        conversation_id: parent_ticket_id
      }
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('not-json')
      allow(Rails.logger).to receive(:error)

      result = described_class.new(
        params: {
          metadata: { parent_tenant_ticket_id: parent_ticket_id, channel_context: {} }
        }.with_indifferent_access
      ).send(:scope_switch_group_id)

      expect(result).to be_nil
      expect(Rails.logger).to have_received(:error)
        .with(a_string_including('SuggestTicketCreationIntent::Dm scope switch JSON parse error'))
    end
  end

  describe '#parse_scope_switch_json' do
    it 'logs and returns nil when JSON is invalid' do
      allow(Rails.logger).to receive(:error)

      result = described_class.new(params: params).send(:parse_scope_switch_json, 'not-json')

      expect(result).to be_nil
      expect(Rails.logger).to have_received(:error)
        .with(a_string_including('SuggestTicketCreationIntent::Dm scope switch JSON parse error'))
    end
  end
end
