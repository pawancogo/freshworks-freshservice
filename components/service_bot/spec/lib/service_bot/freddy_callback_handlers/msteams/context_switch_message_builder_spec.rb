# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder do
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  def params(options = {})
    {
      'product': 'freshservice',
      'advice_callback_url': 'https://va-ms-slack.freshttl.com/service_bot/freddy/intent',
      'account_id': '1',
      'group_id': '3635',
      'query_text': 'i need to raise a travel request',
      'parent_query_text': 'i need to raise a travel request',
      'query_text_locale': 'en',
      'intent_preferences': {
        'smalltalk_enabled': true,
        'nlu_enabled': true,
        'solution_articles_enabled': true,
        'solution_articles_include_private': true,
        'solution_articles_size': 10,
        'static_action_classes': %w[fservice_agent_actions fservice_requester_actions],
        'chatgpt_enabled': true,
        'conversational_form_fill': true
      },
      'conversation_id': '4d488e63-45f7-4567-bb2b-6f26d1e81280',
      'message_id': '98cb2539-7d1a-4c09-a42d-f4df9938fba0',
      'channel_type': 'chat',
      'channel_product': 'ms_teams',
      'channel_context': {
        'user_email': 'sample@freshservice.com',
        'account_id': 1,
        'request_id': '28b4d4c9-4fbb-4955-bf13-19d20933c7e9',
        'portal_id': 3635,
        'fs_request_id': '3f21558e-86e3-4b6f-94f7-2f9e1281a92a',
        'user_id': 47270,
        'timezone': '-05:00',
        'event_type': 'message_received',
        'scope': options[:scope],
        'channel_type': 'MS_TEAMS',
        'channel_id': 7839866231326612000,
        'group_parent_id': '5946',
        'group_id': '7839866231326734264',
        'intent_preferences': {
          'solution_articles_enabled': true,
          'service_items_enabled': true
        }
      },
      'responses': [
        {
          'intent_type': 'create_service_request_complex_form',
          'intent_meta': {
            'service_items': [
              {
                'id_at_source': '151839'
              }
            ],
            'service_item_id': '1',
            'status': 'COMPLEX_FORM'
          },
          'nlu_intent': 'service_items'
        }
      ]
    }.with_indifferent_access
  end

  def default_message
    "#{User.current.name}, continuing the conversation from the channel about this: **i need to raise a travel request**"
  end

  context 'when Agent Studio is enabled without conversational MS Teams channel support' do
    it 'still builds the context switch message' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
      allow_any_instance_of(Account).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(ServiceBot::Msteams::TeamName).to receive(:new).and_return(double(call: 'Team A'))
      allow(ServiceBot::Msteams::ChannelName).to receive(:new).and_return(double(call: 'General'))

      msg = ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP' })).call
      expect(msg).to include('Team A').and(include('General'))
    end
  end

  context 'when conversational_support_in_channel is disabled' do
    it 'skips calling platform channel apis and returns nil' do
      allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(false)
      expect(ServiceBot::Msteams::TeamName).to receive(:new).never
      expect(ServiceBot::Msteams::ChannelName).to receive(:new).never
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP' })).call).to be nil
    end
  end

  context 'when conversational_support_in_channel is enabled' do
    context 'when team name is nil' do
      it 'returns context switch message with default channel name' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(ServiceBot::Msteams::TeamName).to receive(:new).and_return(double('TeamName', call: nil))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP' })).call).to eq(default_message)
      end
    end

    context 'when Team name is present and channel name is nil' do
      it 'returns context switch message with default channel name' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(ServiceBot::Msteams::TeamName).to receive(:new).and_return(double('TeamName', call: 'time travelers'))
        allow(ServiceBot::Msteams::ChannelName).to receive(:new).and_return(double('ChannelName', call: nil))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP' })).call).to eq(default_message)
      end
    end

    context 'when channel name and team name both are present' do
      it 'returns context switch message with team and channel name' do
        @agent.make_current
        context_switch_message = "#{User.current.name}, continuing the conversation from **time travelers -> general** about this: **i need to raise a travel request**"
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(ServiceBot::Msteams::TeamName).to receive(:new).and_return(double('TeamName', call: 'time travelers'))
        allow(ServiceBot::Msteams::ChannelName).to receive(:new).and_return(double('ChannelName', call: 'general'))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: params({ scope: 'GROUP' })).call).to eq(context_switch_message)
      end
    end

    context 'when query_text is blank (A3-style payload)' do
      it 'uses intent_params.messages[0].annotations[0].data.label' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(ServiceBot::Msteams::TeamName).to receive(:new).and_return(double('TeamName', call: nil))

        payload = params({ scope: 'GROUP' }).except(:query_text, :parent_query_text).merge(
          intent_params: {
            messages: [
              {
                type: 'text',
                annotations: [
                  { type: 'solution_article', data: { id: '18617', label: 'vpn connection' } },
                  { type: 'file', data: { id: 'x', label: 'Other.pdf' } }
                ]
              }
            ]
          }
        )
        expected = "#{User.current.name}, continuing the conversation from the channel about this: **vpn connection**"
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder.new(params: payload).call).to eq(expected)
      end
    end
  end
end
