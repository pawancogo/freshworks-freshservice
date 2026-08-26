# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler do
  include Catalog::ItemHelper

  def sr_create_intent_params(item, scope = 'DM')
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
        static_actions_enabled: true
      },
      channel_type: 'chat',
      channel_product: 'slack',
      channel_context: {
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        recieved_at: 1632490671197,
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: scope,
        channel_type: 'MS_TEAMS',
        group_id: nil,
        channel_thread_id: nil
      },
      responses: [
        {
          'intent_type': 'create_service_request',
          'nlu_intent': 'service_items',
          'intent_meta': {
            'service_item_id': item.id,
            'status': :INVALID,
            'fields': [
              {
                'name': 'employee_first_name',
                'value': 'Surya'
              },
              {
                'name': 'end_date',
                'value': '2023-07-03T14:50:59+05:30'
              },
              {
                'name': 'simple_date',
                'value': '2023-07-01T14:50:59+05:30'
              },
              {
                'name': 'random_field',
                'value': 'random_value'
              }
            ]
          }
        }
      ],
      id: 'msteams'
    }.with_indifferent_access
  end

  def check_dm_payload
    { is_markdown: true, body: { "MS_TEAMS" => { "type" => "MESSAGE", "text" => "Given the nature of your question involving access privileges, I'll provide instructions in a private direct message." } }, realm: "ms_teams", realm_thread_id: nil, group_id: nil, act_as: "bot" }
  end

  describe '#call' do
    context 'when scope is GROUP' do
      it 'posts context switch message, ask to check DM in channel and create sr message to DM' do
        @agent.make_current
        item = double('Item', id: 1)
        payload = sr_create_intent_params(item, 'GROUP')
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: check_dm_payload).and_return(double('FreshconnectProxy', call: {}))
        expect(ServiceBot::Msteams::SrCreatedMessage).to receive(:new).with(params: payload.merge(context_switch_message: nil, show_ai_disclaimer: false)).and_return(double('FreshconnectProxy', call: {}))
        ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      end
    end

    context 'when scope is DM' do
      it 'posts create sr message to DM' do
        @agent.make_current
        item = double('Item', id: 1)
        payload = sr_create_intent_params(item, 'DM')
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(ServiceBot::Msteams::SrCreatedMessage).to receive(:new).with(params: payload.merge(context_switch_message: nil, show_ai_disclaimer: true)).and_return(double('FreshconnectProxy', call: {}))
        ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      end

      it 'skips calling platform channel apis and returns context switch message as nil' do
        @agent.make_current
        item = double('Item', id: 1)
        payload = sr_create_intent_params(item, 'DM')
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(ServiceBot::Msteams::SrCreatedMessage).to receive(:new).with(params: payload.merge(context_switch_message: nil, show_ai_disclaimer: true)).and_return(double('FreshconnectProxy', call: {}))
        expect(ServiceBot::Msteams::TeamName).to receive(:new).never
        expect(ServiceBot::Msteams::ChannelName).to receive(:new).never
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      end

      it 'ask user to check dm is not posted to channel' do
        @agent.make_current
        item = double('Item', id: 1)
        payload = sr_create_intent_params(item, 'DM')
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        expect(ServiceBot::Msteams::SrCreatedMessage).to receive(:new).with(params: payload.merge(context_switch_message: nil, show_ai_disclaimer: true)).and_return(double('FreshconnectProxy', call: {}))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: check_dm_payload).never
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new).with(params: payload).and_return(double('ContextSwitchMessageBuilder', call: nil))
        ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler.new(params: payload).call
      end
    end
  end
end
