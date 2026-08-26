# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::MessageDeliveredHandler::ContextSwitch do

  subject { described_class.new(params: payload) }

  before do
    BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
    allow(BaseRedis).to receive(:remove_key)
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow(BaseRedis).to receive(:key_exists?).with("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2").and_return(true)
  end

  after do
    BaseRedis.remove_key("VA_SCOPE_SWITCH:#{@account}:26858be1-1c8a-4ef2")
  end

  def payload(options = {})
    {
      "event": "MESSAGE_DELIVERED",
      "channel_type": options.fetch(:channel_type, "SLACK"),
      "client": {
        "account_domain": "share-.freshttl.com",
        "account_id": "1"
      },
      "item": {
        "ext_ch_msg_id": "17107408.035229",
        "reference_id": "VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2"
      },
      "version": "channel"
    }
  end

  describe '#call' do
    it 'calls post_freddy_context_switch_event' do
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::FreddyContextSwitchWorker,
        params: {
          channel_context: hash_including(
            account_id: @account.id,
            channel_type: 'SLACK',
            conversation_id: '26858be1-1c8a-4ef2',
            dm_thread_id: '17107408.035229',
            group_id: '7839866231326721014',
            user_id: @agent.id
          )
        }
      )
      subject.call
    end
    it 'calls post_freddy_context_switch_event but not removes redis key' do
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::FreddyContextSwitchWorker,
        params: {
          channel_context: hash_including(
            account_id: @account.id,
            channel_type: 'SLACK',
            conversation_id: '26858be1-1c8a-4ef2',
            dm_thread_id: '17107408.035229',
            group_id: '7839866231326721014',
            user_id: @agent.id
          )
        }
      )
      subject.call
    end
    it 'calls post_freddy_context_switch_event but not removes redis key' do
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
      allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::FreddyContextSwitchWorker,
        params: {
          channel_context: hash_including(
            account_id: @account.id,
            channel_type: 'SLACK',
            conversation_id: '26858be1-1c8a-4ef2',
            dm_thread_id: '17107408.035229',
            group_id: '7839866231326721014',
            user_id: @agent.id
          )
        }
      )
      subject.call
    end
    it 'calls post_freddy_context_switch_event but not removes redis key' do
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(false)
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::FreddyContextSwitchWorker,
        params: {
          channel_context: hash_including(
            account_id: @account.id,
            channel_type: 'SLACK',
            conversation_id: '26858be1-1c8a-4ef2',
            dm_thread_id: '17107408.035229',
            group_id: '7839866231326721014',
            user_id: @agent.id
          )
        }
      )
      subject.call
    end
  end

  describe '#post_message_in_dm_thread' do
    let(:post_message_instance) { instance_double('ServiceBot::Actions::PostMessage') }

    it 'calls ServiceBot::Actions::PostMessage with correct payload' do
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: false, query_text: 'query text', trace_id: '123', ext_channel_id: '4567' }.to_json)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_instance)
      allow(post_message_instance).to receive(:call)
      subject.send(:post_feedback_controls_to_dm_thread)
      subject.call
      expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: kind_of(Hash))
      expect(post_message_instance).to have_received(:call)
      BaseRedis.remove_key('VA_SCOPE_SWITCH:26858be1-1c8a-4ef2')
    end
  end

  describe '#call' do
    it 'calls the necessary methods' do
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: false, query_text: 'query text' }.to_json)
      expect(subject).to receive(:post_freddy_context_switch_event)
      expect(subject).to receive(:post_feedback_controls_to_dm_thread)
      expect(subject).to receive(:post_continue_in_thread_message_in_dm_thread)
      expect(subject).to receive(:remove_context_switch_key_from_redis)
      subject.call
      BaseRedis.remove_key('VA_SCOPE_SWITCH:26858be1-1c8a-4ef2')
    end
  end

  describe '#post_freddy_context_switch_event' do
    it 'enqueues a Sidekiq worker' do
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, params: kind_of(Hash))
      subject.send(:post_freddy_context_switch_event)
    end
  end

  describe '#post_feedback_controls_to_dm_thread' do
    it 'posts a message' do
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
      subject.send(:post_feedback_controls_to_dm_thread)
    end
  end

  describe '#post_continue_in_thread_message_in_dm_thread' do
    it 'posts a message' do
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
      subject.send(:post_continue_in_thread_message_in_dm_thread)
    end

    context 'when channel_type is MS_TEAMS' do
      subject(:msteams_context_switch) { described_class.new(params: payload(channel_type: 'MS_TEAMS')) }

      it 'posts the DM thread continuation message via PostMessage' do
        allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
        post_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: kind_of(Hash)).and_return(post_double)
        msteams_context_switch.send(:post_continue_in_thread_message_in_dm_thread)
        expect(post_double).to have_received(:call)
      end
    end
  end

  describe '#remove_context_switch_key_from_redis' do
    it 'removes the key from Redis' do
      expect(BaseRedis).to receive(:remove_key).with("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2")
      subject.send(:remove_context_switch_key_from_redis)
    end
  end

  describe '#context_switch_key_exists?' do
    it 'checks if the key exists in Redis' do
      expect(BaseRedis).to receive(:key_exists?).with("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2")
      subject.send(:context_switch_key_exists?)
    end
  end

  describe '#call' do
    context 'when the context switch key does not exist' do
      it 'returns early' do
        allow(subject).to receive(:context_switch_key_exists?).and_return(false)
        expect(subject).not_to receive(:post_freddy_context_switch_event)
        expect(subject).not_to receive(:post_feedback_controls_to_dm_thread)
        expect(subject).not_to receive(:post_continue_in_thread_message_in_dm_thread)
        expect(subject).not_to receive(:remove_context_switch_key_from_redis)
        subject.call
      end
    end
  end

  describe '#post_feedback_controls_to_dm_thread' do
    context 'when is_summary_response is false' do
      it 'returns early' do
        allow(BaseRedis).to receive(:get_key).and_return({ 'is_summary_response' => false }.to_json)
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        subject.send(:post_feedback_controls_to_dm_thread)
      end
    end
  end

  describe '#post_feedback_controls_to_dm_thread' do
    context 'when is_summary_response is true' do
      it 'calls ServiceBot::Actions::PostMessage' do
        BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        subject.send(:post_feedback_controls_to_dm_thread)
      end
    end
  end

  it 'sets the users and locale to "de"' do
    @agent.language = 'de'
    @agent.save
    BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2", { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json)
    User.reset_current
    subject.call
    expect(User.current.language).to eq('de')
  end

  describe 'agent deployment branching' do
    before do
      BaseRedis.set_key(
        "VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2",
        {
          group_id: '7839866231326721014',
          user_id: @agent.id,
          is_summary_response: true,
          query_text: 'query text'
        }.to_json
      )
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
    end

    def stub_agent_deployed(deployed:)
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(@account.id, 'SLACK')
        .and_return(deployed)
    end

    context 'when agent is deployed on the channel at account level' do
      before { stub_agent_deployed(deployed: true) }

      it 'does not enqueue FreddyContextSwitchWorker and calls A3 ContextSwitch' do
        context_switch = instance_double(IntegrationServices::Services::A3::ContextSwitch, call: true)
        allow(IntegrationServices::Services::A3::ContextSwitch).to receive(:new).and_return(context_switch)
        expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, anything)

        described_class.new(params: payload).call

        expect(IntegrationServices::Services::A3::ContextSwitch).to have_received(:new)
      end

      it 'calls IntegrationServices::Services::A3::ContextSwitch with context switch payload' do
        context_switch = instance_double(IntegrationServices::Services::A3::ContextSwitch, call: true)
        expect(IntegrationServices::Services::A3::ContextSwitch).to receive(:new).with(
          payload: {
            parent_tenant_ticket_id: '26858be1-1c8a-4ef2',
            context_switch_tenant_ticket_id: '17107408.035229',
            channel_product: 'SLACK',
            user_id: @agent.id
          }
        ).and_return(context_switch)
        expect(context_switch).to receive(:call)

        described_class.new(params: payload).call
      end
    end

    context 'when agent studio is enabled but not deployed on the channel' do
      before do
        allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
        allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
          .with(@account.id, 'SLACK')
          .and_return(false)
      end

      it 'enqueues FreddyContextSwitchWorker instead of calling A3 ContextSwitch' do
        expect(IntegrationServices::Services::A3::ContextSwitch).not_to receive(:new)
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::FreddyContextSwitchWorker,
          hash_including(
            params: {
              channel_context: hash_including(
                channel_type: 'SLACK',
                conversation_id: '26858be1-1c8a-4ef2',
                dm_thread_id: '17107408.035229',
                group_id: '7839866231326721014',
                user_id: @agent.id
              )
            }
          )
        )

        described_class.new(params: payload).call
      end
    end

    context 'when agent studio is disabled' do
      before { stub_agent_deployed(deployed: false) }

      it 'enqueues FreddyContextSwitchWorker with nested channel_context payload' do
        expect(IntegrationServices::Services::A3::ContextSwitch).not_to receive(:new)
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::FreddyContextSwitchWorker,
          hash_including(
            params: {
              channel_context: hash_including(
                channel_type: 'SLACK',
                conversation_id: '26858be1-1c8a-4ef2',
                dm_thread_id: '17107408.035229',
                group_id: '7839866231326721014',
                user_id: @agent.id
              )
            }
          )
        )

        described_class.new(params: payload).call
      end
    end
  end

  context 'when channel_type is GCHAT' do
    def gchat_payload(options = {})
      {
        "event": "MESSAGE_DELIVERED",
        "channel_type": "GCHAT",
        "client": {
          "account_domain": "sample.freshttl.com",
          "account_id": "1",
          "channel_unique_id": "spaces/AAAAyyyyyyy"
        },
        "item": {
          "ext_ch_msg_id": "spaces/AAAA/messages/msg1",
          "ext_ch_thread_id": "spaces/AAAA/threads/t1",
          "reference_id": "VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2"
        },
        "version": "channel"
      }
    end

    subject { described_class.new(params: gchat_payload) }

    before do
      BaseRedis.set_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2",
                        { group_id: '7839866231326721014', user_id: @agent.id,
                          is_summary_response: true, query_text: 'gchat query' }.to_json)
    end

    after do
      BaseRedis.remove_key("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2")
    end

    describe '#thread_id (private)' do
      it 'uses ext_ch_thread_id from item when present' do
        expect(subject.send(:thread_id)).to eq('spaces/AAAA/threads/t1')
      end

      it 'falls back to ext_ch_msg_id when ext_ch_thread_id is absent' do
        subject_no_thread = described_class.new(params: gchat_payload.merge(
          item: { ext_ch_msg_id: 'spaces/AAAA/messages/fallback', reference_id: "VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2" }
        ))
        expect(subject_no_thread.send(:thread_id)).to eq('spaces/AAAA/messages/fallback')
      end
    end

    describe '#gchat? (private)' do
      it 'returns true for GCHAT channel_type' do
        expect(subject.send(:gchat?)).to be true
      end
    end

    describe '#keep_redis_key? (private)' do
      it 'returns false for GCHAT (always remove key)' do
        expect(subject.send(:keep_redis_key?)).to be false
      end
    end

    describe '#thread_message_payload (private)' do
      it 'uses :gchat_simple_message template for GCHAT' do
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
          hash_including(template: :gchat_simple_message)
        ).and_return(double('factory', dm_payload: {}))
        subject.send(:thread_message_payload)
      end
    end

    describe '#call' do
      it 'enqueues FreddyContextSwitchWorker and removes redis key' do
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double(dm_payload: {}))
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::FreddyContextSwitchWorker,
          params: { channel_context: hash_including(channel_type: 'GCHAT') }
        )
        subject.call
        expect(BaseRedis).to have_received(:remove_key).with("VA_SCOPE_SWITCH:#{@account.id}:26858be1-1c8a-4ef2")
      end
    end
  end
end
