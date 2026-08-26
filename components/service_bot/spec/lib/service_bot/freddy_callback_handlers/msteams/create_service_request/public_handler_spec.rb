# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePublicHandler do
  include Catalog::ItemHelper
  include TicketHelper

  def sr_create_intent_params(item)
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
        channel_type: 'SLACK',
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        recieved_at: 1632490671197,
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: "GROUP",
        group_id: nil,
        channel_thread_id: nil
      },
      responses: [
        {
          "intent_type": "create_service_request",
          "nlu_intent": "service_items",
          "intent_meta": {
            "service_item_id": item.id,
            "status": :INVALID,
            "fields": [
              {
                "name": "employee_first_name",
                "value": "Surya"
              },
              {
                "name": "end_date",
                "value": "2023-07-03T14:50:59+05:30"
              },
              {
                "name": "simple_date",
                "value": "2023-07-01T14:50:59+05:30"
              },
              {
                "name": "random_field",
                "value": "random_value"
              }
            ]
          }
        }
      ],
      id: 'msteams'
    }.with_indifferent_access
  end

  describe '#call' do
    it 'posts create sr message to DM' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = sr_create_intent_params(item).merge({show_ai_disclaimer: true, ticket: ticket})
      expect(ServiceBot::Msteams::SrCreatedMessage).to receive(:new).with(params: payload).and_return(double('FreshconnectProxy', call: {}))
      ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: payload).call
    end

    it 'posts create sr message to channel and ticket card to dm' do
      @agent.make_current
      item = double('Item', id: 1)
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      payload = sr_create_intent_params(item).merge({show_ai_disclaimer: true, ticket: ticket})
      expect(ServiceBot::Actions::PostMessage).to receive(:new).twice.with(payload: anything).and_return(double('PostMessage', call: 'success'))
      ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePublicHandler.new(params: payload).call
    end
  end
end
