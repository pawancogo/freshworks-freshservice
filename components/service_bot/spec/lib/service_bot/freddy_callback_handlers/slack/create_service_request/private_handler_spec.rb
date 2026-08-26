# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler do
  include TicketHelper

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def sr_create_intent_params(options = {})
    {
      product: 'freshservice',
      advice_callback_url: 'https://surya-2021-sep-23.freshgame.com/answer_bot/freddy/slack/intent',
      account_id: '1',
      group_id: '1000001738',
      query_text: 'test',
      query_text_locale: 'en',
      intent_preferences: {
        smalltalk_enabled: true,
        nlu_enabled: true,
        solution_articles_enabled: true,
        solution_articles_include_private: true,
        solution_articles_size: 10,
        service_items_enabled: true,
        service_items_include_private: true,
        service_items_size: 10,
        static_actions_enabled: true,
        static_action_classes: %w[
          fservice_agent_actions
          fservice_requester_actions
        ],
        canned_responses_enabled: false,
        canned_responses_size: nil,
        include_solution_article_description: true,
        include_service_item_description: true
      },
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '1632490670.001600',
      channel_type: 'chat',
      channel_product: 'slack',
      channel_context: {
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        channel_type: 'SLACK',
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        recieved_at: 1632490671197,
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: options[:scope] || 'DM',
        group_id: options[:group_id] || nil,
        channel_thread_id: options[:channel_thread_id] || nil,
        dm_thread_id: options[:dm_thread_id] || nil,
        external_group_id: options[:external_group_id] || nil
      },
      responses: [
        {
          'intent_type': 'create_service_request',
          'nlu_intent': 'service_items',
          'intent_meta': {
            'service_item_id': options[:item].id,
            'status': :INVALID,
            'fields': [
              {
                'name': 'one_piece',
                'value': 'monkey.d.luffy'
              }
            ]
          }
        }
      ],
      id: 'slack',
      success_message: 'Your request has been created. Here\'s the ticket for your reference.'
    }.with_indifferent_access
  end

  context 'when scope is GROUP' do
    it 'posts context switch message, ask to check DM in channel and create sr message to DM' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = sr_create_intent_params({ item: item, scope: 'GROUP' }).merge(ticket: ticket)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {}))
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).and_return(double('FreddyContextSwitchEvent', call: {}))
      expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('SrChannelScope', call: {}))
      ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
    end

    it 'posts context switch message, ask to check DM in channel and create sr message to DM' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      BaseRedis.set_key_and_expiry(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: "a14cda08-37e5-488b-8617-ff890519a727"} , { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json, 300)
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = sr_create_intent_params({ item: item, scope: 'DM', dm_thread_id: '12345', external_group_id: '4567' }).merge(ticket: ticket)
      ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      BaseRedis.remove_key(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: "a14cda08-37e5-488b-8617-ff890519a727"})
    end

    it 'posts context switch message, ask to check DM in channel and create sr message to DM' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(false)
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      BaseRedis.set_key_and_expiry(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: "a14cda08-37e5-488b-8617-ff890519a727"} , { group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' }.to_json, 300)
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = sr_create_intent_params({ item: item, scope: 'DM', dm_thread_id: '12345', external_group_id: '4567' }).merge(ticket: ticket)
      ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).never
      BaseRedis.remove_key(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: "a14cda08-37e5-488b-8617-ff890519a727"})
    end

    it 'posts context switch message, ask to check DM in channel and create sr message to DM when redis key is present' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      BaseRedis.set_key_and_expiry(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: "a12314cda08-37e5-488b-8617-ff890519a727"} , [ group_id: '7839866231326721014', user_id: @agent.id, is_summary_response: true, query_text: 'query text' ], 300)
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = sr_create_intent_params({ item: item, scope: 'DM', dm_thread_id: '12345', external_group_id: '4567' }).merge(ticket: ticket)
      ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).never
      BaseRedis.remove_key(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: "a12314cda08-37e5-488b-8617-ff890519a727"})

    end
    it 'posts context switch message, ask to check DM in channel and create sr message to DM when redis is not in correct format' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
      allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
      BaseRedis.set_key_and_expiry(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: "a14cda08-37e5-488b-8617-ff890519a727"} , "{invalid: json}", 300)
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = sr_create_intent_params({ item: item, scope: 'DM', dm_thread_id: '12345', external_group_id: '4567' }).merge(ticket: ticket)
      ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).never
      BaseRedis.remove_key(Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: "a14cda08-37e5-488b-8617-ff890519a727"})
    end
  end

  context 'when scope is DM' do
    it 'skips ask to check DM in channel, context switch event and posts create sr message to DM' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = sr_create_intent_params({ item: item }).merge(ticket: ticket)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {}))
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).never
      expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('SrChannelScope', call: nil))
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: payload).never
      expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).never
      ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
    end
  end

  context 'post ticket conversation' do
    before do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    end
    context 'when slack_dm_thread_support? is true' do
      it 'sends thread reference id in payload' do
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        @agent.make_current
        item = double('Item', id: 1)
        ticket = create_ticket({ status: 2, requester_id: @agent.id })
        payload = sr_create_intent_params({ item: item }).merge(ticket: ticket)
        obj = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload)
        obj.call
        expect(obj.send(:ticket_reference_id)[:reference_id]).to eq("SERVICEBOT_NOTIFICATION_THREAD:#{@agent.id}:#{ticket.display_id}:ticket:dm")
      end
    end

    context 'when slack_dm_thread_support? is false' do
      it 'sets thread reference id nil value' do
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
        @agent.make_current
        item = double('Item', id: 1)
        ticket = create_ticket({ status: 2, requester_id: @agent.id })
        payload = sr_create_intent_params({ item: item }).merge(ticket: ticket)
        obj = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload)
        obj.call
        expect(obj.send(:ticket_reference_id)[:reference_id]).to be nil
      end
    end
  end

  context 'when slack_dm_thread_support_enabled is enabled' do
    context 'when scope is GROUP' do
      it 'skips posting context switch event' do
        item = double('Item', id: 1)
        ticket = create_ticket({ status: 2, requester_id: @agent.id })
        payload = sr_create_intent_params({ item: item, scope: 'GROUP' }).merge(ticket: ticket)
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('SrChannelScope', call: nil))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {})).twice
        ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      end
    end

    context 'when scope is DM' do
      it 'skips posting context switch event' do
        item = double('Item', id: 1)
        ticket = create_ticket({ status: 2, requester_id: @agent.id })
        payload = sr_create_intent_params({ item: item, scope: 'DM' }).merge(ticket: ticket)
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('SrChannelScope', call: nil))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('FreshconnectProxy', call: {})).twice
        ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      end

      it 'calls service bot notification thread class and saves the thread id' do
        item = double('Item', id: 1)
        ticket = create_ticket({ status: 2, requester_id: @agent.id, display_id: 456 })
        payload = sr_create_intent_params({ item: item, scope: 'DM', dm_thread_id: '12345' }).merge(ticket: ticket)
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        expect(ServiceBot::MessageDeliveredHandler::Notification).to receive(:new).with(params: { "channel_type": "SLACK", "item": { "ext_ch_msg_id": '12345', "reference_id": "SERVICEBOT_NOTIFICATION_THREAD:#{User.current.id}:456:ticket:dm" } }).and_return(double('Notification', call: nil))
        ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      end
    end
  end

  context 'when slack_dm_thread_support_enabled is not enabled' do
    context 'when scope is GROUP' do
      it 'posts context switch event for GROUP scope' do
        item = double('Item', id: 1)
        ticket = create_ticket({ status: 2, requester_id: @agent.id })
        payload = sr_create_intent_params({ item: item, scope: 'GROUP' }).merge(ticket: ticket)
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:conversational_support_in_slack_channel?).and_return(true)
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::FreddyContextSwitchWorker, any_args)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).with(params: payload).and_return(double('SrChannelScope', call: nil))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('FreshconnectProxy', call: {}))
        ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      end
    end
  end

  describe '#notify_user' do
    it 'calls post_or_update_message if mee_slack_streaming is enabled' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = sr_create_intent_params({ item: item, scope: 'DM' }).merge(ticket: ticket)
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler).to receive(:post_or_update_message).and_return('streaming success')
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(
        params: payload
      )
      expect(private_handler.send(:notify_user)).to eq('streaming success')
    end
  end
end
