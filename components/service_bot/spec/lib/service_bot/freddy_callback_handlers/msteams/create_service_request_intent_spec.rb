# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequestIntent do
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
        scope: scope,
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
    context 'when valid' do
      context 'when place service request succeeds for DM scope' do
        it 'places a service request and notifies the user' do
          @agent.make_current
          ticket_double = double('Ticket', display_id: 1)
          place_order_double = double('SrPlaceOrder', execute: true, ticket: ticket_double)
          item = double('Item', id: 1, name: 'Office Desktop')
          validator_double = double('Validator', valid?: true, item_fields_map: {
            employee_first_name: double('employee_first_name', service_field_type: :custom_text),
            end_date: double('end_date', service_field_type: :custom_date_time, date_only?: false),
            simple_date: double('simple_date', service_field_type: :custom_date_time, date_only?: true)
          }.with_indifferent_access)
          allow(ServiceBot::Services::SrPlaceOrder).to receive(:new).and_return(place_order_double)
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).and_return(validator_double)
          expect(ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler).to receive(:new).with(params: sr_create_intent_params(item).merge(item_name: 'Office Desktop', ticket: ticket_double)).and_return(double('PrivateHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequestIntent.new(params: sr_create_intent_params(item)).call
        end
      end

      context 'when place service request succeeds for Group scope' do
        it 'places a service request and notifies the user' do
          @agent.make_current
          item = double('Item', id: 1)
          ticket_double = double('Ticket', display_id: 1)
          place_order_double = double('SrPlaceOrder', execute: true, ticket: ticket_double)
          validator_double = double('Validator', valid?: true, item_fields_map: {
            employee_first_name: double('employee_first_name', service_field_type: :custom_text),
            end_date: double('end_date', service_field_type: :custom_date_time, date_only?: false),
            simple_date: double('simple_date', service_field_type: :custom_date_time, date_only?: true)
          }.with_indifferent_access)
          params = sr_create_intent_params(item, 'GROUP')
          allow(ServiceBot::Services::SrPlaceOrder).to receive(:new).and_return(place_order_double)
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).and_return(validator_double)
          expect(ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePublicHandler).to receive(:new).with(params: params.merge(item_name: 'Office Desktop', ticket: ticket_double)).and_return(double('PublicHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequestIntent.new(params: params).call
        end
      end
    end

    context 'when invalid' do
      it 'shows the fill form button' do
        @category = create_service_category
        @agent.make_current
        Account.current.main_portal_from_cache.make_current
        item = double('Item', id: 1)
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(double('CreateServiceRequestIntent', valid?: false))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill).to receive(:new).with(params: sr_create_intent_params(item)).and_return(instance_double('SrPartialFormFill', call: nil))
        subject = ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequestIntent.new(params: sr_create_intent_params(item))
        subject.call
      end
    end
  end
end
