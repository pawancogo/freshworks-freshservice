# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler do
  include TicketHelper

  def sr_create_intent_params(options: {})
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
        dm_thread_id: options[:dm_thread_id],
        external_group_id: 'S',
        channel_unique_id: 'ABCD1234',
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
        scope: 'GROUP',
        group_id: '12345',
        channel_thread_id: '1233.444449'
      },
      responses: [
        {
          'intent_type': 'create_service_request',
          'nlu_intent': 'service_items',
          'intent_meta': {
            'service_item_id': 1234,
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
      ticket: options[:ticket],
      id: 'slack',
      success_message: 'Your request has been created. Here\'s the ticket for your reference.'
    }.with_indifferent_access
  end

  before { @agent.make_current }
  it 'posts create sr message to channel' do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
    ticket = create_ticket({ status: 2, requester_id: @agent.id })
    payload = sr_create_intent_params.merge(ticket: ticket)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('FreshconnectProxy', call: {}))
    ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: payload).call
  end
  it 'posts confirmation message to channel and DM thread if dm_thread_id is present' do
    ticket = create_ticket(status: 2, requester_id: @agent.id)
    allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
    params = sr_create_intent_params(options: {dm_thread_id: 'thread123', ticket: ticket})
    allow(ServiceBot).to receive(:thread_unique_ref_id).and_return('ref-123')
    allow(ServicebotThread).to receive(:find_by).with(thread_id: 'thread123', scope: 'group_scope').and_return(double(update!: true))
    expect(ServiceBot::MessageDeliveredHandler::Notification).to receive(:new).with(params: hash_including(item: hash_including(reference_id: 'ref-123'))).and_return(double(call: true))
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double(call: true))
    described_class.new(params: params).call
  end

  it 'skips DM thread handling if dm_thread_id is missing' do
    ticket = create_ticket(status: 2, requester_id: @agent.id)
    params = sr_create_intent_params(options: {dm_thread_id: nil, ticket: ticket})
    expect(ServiceBot::MessageDeliveredHandler::Notification).not_to receive(:new)
    expect(ServicebotThread).not_to receive(:find_by)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double(call: true))
    described_class.new(params: params).call
  end
end
