# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler, type: :unit do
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

  describe 'A3-specific behavior' do
    let(:handler) { described_class.new(params: base_params) }

    it 'always enables dm thread support without querying account flags' do
      allow(Account.current).to receive(:slack_dm_thread_support?)
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?)

      expect(handler.send(:dm_thread_support?)).to be(true)
      expect(Account.current).not_to have_received(:slack_dm_thread_support?)
      expect(Account.current).not_to have_received(:chat_ai_agent_studio_enabled?)
    end

    it 'always enables slack streaming without querying account flags' do
      allow(Account.current).to receive(:mee_slack_streaming?)

      expect(handler.send(:slack_streaming_enabled?)).to be(true)
      expect(Account.current).not_to have_received(:mee_slack_streaming?)
    end

    it 'always enables slack reactions without querying account flags' do
      allow(Account.current).to receive(:mee_slack_reactions_write?)

      expect(handler.send(:slack_reactions_write_enabled?)).to be(true)
      expect(Account.current).not_to have_received(:mee_slack_reactions_write?)
    end

    it 'enables conversational scope-switch messaging for group scope only' do
      group_handler = described_class.new(params: base_params.deep_merge(channel_context: { scope: 'GROUP' }))
      dm_handler = described_class.new(params: base_params.deep_merge(channel_context: { scope: 'DM' }))

      allow(Account.current).to receive(:conversational_support_in_slack_channel?)

      expect(group_handler.send(:conversational_support_enabled?)).to be(true)
      expect(dm_handler.send(:conversational_support_enabled?)).to be(false)
      expect(Account.current).not_to have_received(:conversational_support_in_slack_channel?)
    end

    it 'invokes save_slack_meta_info from call when emoji_support? is true' do
      slack_thread = instance_double(ServicebotThread, meta: {})
      allow(slack_thread).to receive(:update!)
      allow(ServicebotThread).to receive(:non_auto_ticket).and_return(double(find_by: slack_thread))

      allow(handler).to receive(:ask_user_to_check_dm_in_channel)
      allow(handler).to receive(:set_va_scope_switch_metadata_in_redis)
      allow(handler).to receive(:post_scope_switch_message)
      allow(handler).to receive(:notify_user)
      allow(handler).to receive(:save_thread_id)
      allow(handler).to receive(:post_ticket_sync_message_in_dm_thread)
      allow(handler).to receive(:handle_context_switch_flow)

      handler.call

      expect(slack_thread).to have_received(:update!).with(meta: { realm_id: 'g1' })
    end

    it 'skips save_slack_meta_info from call when emoji_support? is false' do
      params_without_emoji = base_params.deep_merge(
        channel_context: { dm_thread_id: nil, external_group_id: nil }
      )
      emoji_handler = described_class.new(params: params_without_emoji)

      allow(emoji_handler).to receive(:ask_user_to_check_dm_in_channel)
      allow(emoji_handler).to receive(:set_va_scope_switch_metadata_in_redis)
      allow(emoji_handler).to receive(:post_scope_switch_message)
      allow(emoji_handler).to receive(:notify_user)
      allow(emoji_handler).to receive(:save_thread_id)
      allow(emoji_handler).to receive(:post_ticket_sync_message_in_dm_thread)
      allow(emoji_handler).to receive(:handle_context_switch_flow)

      expect(emoji_handler).not_to receive(:save_slack_meta_info)

      emoji_handler.call
    end

    it 'does not post Freddy context-switch events during call' do
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)
      allow(handler).to receive(:handle_context_switch_flow)
      allow(handler).to receive(:save_thread_id)
      allow(handler).to receive(:save_slack_meta_info)
      allow(handler).to receive(:post_ticket_sync_message_in_dm_thread)
      allow(handler).to receive(:ask_user_to_check_dm_in_channel)
      allow(handler).to receive(:set_va_scope_switch_metadata_in_redis)
      allow(handler).to receive(:post_scope_switch_message)
      allow(handler).to receive(:notify_user)

      handler.call
    end

    it 'runs save_slack_meta_info and handle_context_switch_flow when emoji and scope-switch data are present' do
      scope_switch_json = {
        group_id: 'g1',
        group_thread_id: 'th-g',
        ext_channel_id: 'C1'
      }.to_json
      slack_thread = instance_double(ServicebotThread, update!: true, meta: {})
      thread_scope = double(find_by!: slack_thread, find_by: slack_thread)
      context_switch_handler = described_class.new(
        params: base_params.deep_merge(channel_context: { channel_type: 'SLACK' })
      )

      allow(BaseRedis).to receive(:get_key).and_return(scope_switch_json)
      allow(ServicebotThread).to receive(:non_auto_ticket).and_return(thread_scope)
      allow(SlackBlockKitBuilder).to receive(:render).and_return({})
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))
      allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new)
        .and_return(instance_double(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper, call: true))
      allow(context_switch_handler).to receive(:ask_user_to_check_dm_in_channel)
      allow(context_switch_handler).to receive(:set_va_scope_switch_metadata_in_redis)
      allow(context_switch_handler).to receive(:post_scope_switch_message)
      allow(context_switch_handler).to receive(:notify_user)
      allow(context_switch_handler).to receive(:save_thread_id)
      allow(context_switch_handler).to receive(:post_ticket_sync_message_in_dm_thread)

      expect(context_switch_handler).to receive(:save_slack_meta_info).and_call_original
      expect(context_switch_handler).to receive(:handle_context_switch_flow).and_call_original
      expect(BaseRedis).to receive(:remove_key)

      context_switch_handler.call
    end
  end

  describe '#save_thread_id' do
    it 'invokes MessageDeliveredHandler::Notification with ticket reference' do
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
  end
end
