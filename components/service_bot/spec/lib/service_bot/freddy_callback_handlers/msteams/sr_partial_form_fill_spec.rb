# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill do

  def params(item, scope, intent_type: 'create_service_request_partial_form')
    ActionController::Parameters.new({
                                       "channel_context": {
                                         "user_email": "gnanasuriyan.gnanaoli@freshworks.com",
                                         "account_id": 34322,
                                         "request_id": "84c74a78-1cd9-400c-ab8d-32b5ffecba89",
                                         "portal_id": 1000009755,
                                         "fs_request_id": "de1fa083-b104-4a3d-8824-d8b083d5b851",
                                         "user_id": 1000128284,
                                         "event_type": "message_received",
                                         "scope": scope,
                                         "channel_type": "SLACK",
                                         "channel_id": 7839866231326600499,
                                         "intent_preferences": {
                                           "solution_articles_enabled": true,
                                           "service_items_enabled": true
                                         },
                                         "markdown_text": "I have printer issues"
                                       },
                                       "responses": [{
                                                       "intent_type": intent_type,
                                                       "nlu_intent": "service_items",
                                                       "intent_meta": {
                                                         "service_item_id": item.id,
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
                                                           }
                                                         ]
                                                       }
                                                     }],
                                       "id": "slack"
                                     })
  end

  def item_double(complex: false)
    double('Item', name: 'Sample', id: 1, display_id: 1, catalog_item_url: 'https://localhost.freshservice-dev.com/catalog/items/1', va_complex_form?: complex)
  end

  describe '#call' do
    context 'when item is present' do
      context 'when scope is DM' do
        it 'calls private handler' do
          @agent.make_current
          expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PrivateHandler).to receive(:new).with(params: params(item_double, 'DM')).and_return(double('PrivateHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill.new(params: params(item_double, 'DM')).call
        end
      end

      context 'when scope is Group and intent type is create_service_request_partial_form' do
        it 'calls private handler' do
          @agent.make_current
          expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PrivateHandler).to receive(:new).with(params: params(item_double, 'GROUP')).and_return(double('PublicHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill.new(params: params(item_double, 'GROUP')).call
        end
      end

      context 'when scope is Group and intent type is create_service_request_complex_form' do
        it 'calls public handler' do
          @agent.make_current
          request_params = params(item_double, 'GROUP', intent_type: 'create_service_request_complex_form')
          expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PublicHandler).to receive(:new).with(params: request_params).and_return(double('PublicHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill.new(params: request_params).call
        end
      end
    end

    context 'when item is not present' do
      it 'calls item not found class' do
        @agent.make_current
        payload = params(item_double, 'DM')
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:new).with(params: payload.merge(message: I18n.t('answer_bot.templates.item_not_found'), hide_feedback_buttons: true)).and_return(double('UnknownIntent', call: 'success'))
        expect_any_instance_of(Account).to receive(:catalog_items).and_return(double('catalog_items', find_by: nil))
        ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill.new(params: payload).call
      end
    end
  end
end
