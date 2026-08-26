# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler, type: :unit do
  let(:ticket) do
    instance_double(
      Helpdesk::Ticket,
      requester_id: 1,
      display_id: 42,
      as_blueprint: { ticket_link: 'https://x/t/1', human_display_id: 'INC-1', subject: 'Subject' }
    )
  end

  let(:base_params) do
    {
      conversation_id: 'conv-1',
      channel_context: {
        scope: 'GROUP',
        dm_thread_id: 'th1',
        external_group_id: 'g1'
      },
      client: { channel_unique_id: 'WS1' },
      ticket: ticket
    }.with_indifferent_access
  end

  before do
    @agent.make_current
  end

  describe '#dm_thread_support?' do
    it 'is true when slack_dm_thread_support is enabled' do
      allow(Account.current).to receive_messages(slack_dm_thread_support?: true, chat_ai_agent_studio_enabled?: false)
      handler = described_class.new(params: base_params)
      expect(handler.send(:dm_thread_support?)).to be(true)
    end

    it 'is false when slack_dm_thread_support is disabled' do
      allow(Account.current).to receive(:slack_dm_thread_support?).and_return(false)
      handler = described_class.new(params: base_params)
      expect(handler.send(:dm_thread_support?)).to be(false)
    end

    it 'memoizes a true result so subsequent calls do not re-query flags' do
      allow(Account.current).to receive(:slack_dm_thread_support?).and_return(true)
      handler = described_class.new(params: base_params)
      handler.send(:dm_thread_support?)
      handler.send(:dm_thread_support?)
      expect(Account.current).to have_received(:slack_dm_thread_support?).once
    end
  end

  describe '#dm_thread_support_enabled?' do
    it 'is true for group scope when dm_thread_support? is true' do
      allow(Account.current).to receive_messages(slack_dm_thread_support?: true, chat_ai_agent_studio_enabled?: false)
      handler = described_class.new(params: base_params.deep_merge(channel_context: { scope: 'GROUP' }))
      expect(handler.send(:dm_thread_support_enabled?)).to be(true)
    end

    it 'is false for DM scope even when dm_thread_support? is true' do
      allow(Account.current).to receive_messages(slack_dm_thread_support?: true, chat_ai_agent_studio_enabled?: false)
      handler = described_class.new(params: base_params.deep_merge(channel_context: { scope: 'DM' }))
      expect(handler.send(:dm_thread_support_enabled?)).to be(false)
    end
  end

  describe '#save_thread_id' do
    it 'invokes MessageDeliveredHandler::Notification when dm_thread_support? is true' do
      allow(Account.current).to receive_messages(slack_dm_thread_support?: true, chat_ai_agent_studio_enabled?: false)

      ref = ServiceBot.thread_unique_ref_id(ticket.requester_id, ticket.display_id, 'ticket', 'dm')
      notifier = instance_double(ServiceBot::MessageDeliveredHandler::Notification, call: true)
      expect(ServiceBot::MessageDeliveredHandler::Notification).to receive(:new).with(
        params: hash_including(
          channel_type: 'SLACK',
          item: hash_including(
            ext_ch_msg_id: 'th1',
            reference_id: ref
          )
        )
      ).and_return(notifier)

      described_class.new(params: base_params).send(:save_thread_id)
    end

    it 'does not invoke MessageDeliveredHandler::Notification when dm_thread_support? is false' do
      allow(Account.current).to receive_messages(slack_dm_thread_support?: false, chat_ai_agent_studio_enabled?: false)
      expect(ServiceBot::MessageDeliveredHandler::Notification).not_to receive(:new)

      described_class.new(params: base_params).send(:save_thread_id)
    end
  end

  describe '#ticket_reference_id' do
    it 'returns thread_unique_ref_id when dm_thread_support? is true (line 186)' do
      allow(Account.current).to receive_messages(slack_dm_thread_support?: true, chat_ai_agent_studio_enabled?: false)
      ref = ServiceBot.thread_unique_ref_id(ticket.requester_id, ticket.display_id, 'ticket', 'dm')
      handler = described_class.new(params: base_params)

      expect(handler.send(:ticket_reference_id)[:reference_id]).to eq(ref)
    end

    it 'returns nil reference_id when dm_thread_support? is false (line 186)' do
      allow(Account.current).to receive_messages(slack_dm_thread_support?: false, chat_ai_agent_studio_enabled?: false)
      handler = described_class.new(params: base_params)

      expect(handler.send(:ticket_reference_id)[:reference_id]).to be_nil
    end
  end

  describe '#va_scope_switch_ref_id' do
    it 'returns va_scope_switch_ref_id when dm_thread_support? is true (line 192)' do
      allow(Account.current).to receive_messages(slack_dm_thread_support?: true, chat_ai_agent_studio_enabled?: false)
      ref = ServiceBot.va_scope_switch_ref_id('conv-1')
      handler = described_class.new(params: base_params)

      expect(handler.send(:va_scope_switch_ref_id)[:reference_id]).to eq(ref)
    end

    it 'returns nil reference_id when dm_thread_support? is false (line 192 false branch)' do
      allow(Account.current).to receive_messages(slack_dm_thread_support?: false, chat_ai_agent_studio_enabled?: false)
      handler = described_class.new(params: base_params)

      expect(handler.send(:va_scope_switch_ref_id)[:reference_id]).to be_nil
    end
  end

  describe '#set_va_scope_switch_metadata_in_redis' do
    # Line 199–203: `return unless dm_thread_support? || scope_switch_data.blank?`
    # VaContextSwitchDataStore runs when DM thread support is on OR Redis has no scope-switch payload yet.

    context 'when scope_switch_data is blank (no Redis payload) and dm_thread_support? is false' do
      let(:store_instance) { instance_double(ServiceBot::VaContextSwitchDataStore, call: nil) }

      before do
        allow(Account.current).to receive_messages(slack_dm_thread_support?: false, chat_ai_agent_studio_enabled?: false)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        allow(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: base_params).and_return(store_instance)
      end

      it 'calls VaContextSwitchDataStore because scope_switch_data.blank? is true' do
        described_class.new(params: base_params).send(:set_va_scope_switch_metadata_in_redis)

        expect(ServiceBot::VaContextSwitchDataStore).to have_received(:new).with(params: base_params)
        expect(store_instance).to have_received(:call)
      end
    end

    context 'when scope_switch_data is present and dm_thread_support? is false' do
      before do
        allow(Account.current).to receive_messages(slack_dm_thread_support?: false, chat_ai_agent_studio_enabled?: false)
        allow(BaseRedis).to receive(:get_key).and_return(
          { user_id: 1, group_id: '7839866231326721014', group_thread_id: '1619234382.000400' }.to_json
        )
      end

      it 'does not call VaContextSwitchDataStore because both guards are false' do
        expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)

        described_class.new(params: base_params).send(:set_va_scope_switch_metadata_in_redis)
      end
    end

    context 'when scope_switch_data is present and dm_thread_support? is true' do
      let(:store_instance) { instance_double(ServiceBot::VaContextSwitchDataStore, call: nil) }

      before do
        allow(Account.current).to receive_messages(slack_dm_thread_support?: true, chat_ai_agent_studio_enabled?: false)
        allow(BaseRedis).to receive(:get_key).and_return(
          { user_id: 1, group_id: 'g1', group_thread_id: 'th1' }.to_json
        )
        allow(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: base_params).and_return(store_instance)
      end

      it 'calls VaContextSwitchDataStore because dm_thread_support? is true (line 201 OR branch)' do
        described_class.new(params: base_params).send(:set_va_scope_switch_metadata_in_redis)

        expect(ServiceBot::VaContextSwitchDataStore).to have_received(:new).with(params: base_params)
        expect(store_instance).to have_received(:call)
      end
    end
  end
end
