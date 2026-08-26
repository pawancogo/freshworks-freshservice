# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill do

  def params(item_id, scope: 'DM', intent_type: 'create_service_request_partial_form')
    ActionController::Parameters.new({
                                       'channel_context': {
                                         'user_email': 'gnanasuriyan.gnanaoli@freshworks.com',
                                         'account_id': 34322,
                                         'request_id': '84c74a78-1cd9-400c-ab8d-32b5ffecba89',
                                         'portal_id': 1000009755,
                                         'fs_request_id': 'de1fa083-b104-4a3d-8824-d8b083d5b851',
                                         'user_id': 1000128284,
                                         'event_type': 'message_received',
                                         'scope': scope,
                                         'channel_type': 'SLACK',
                                         'channel_id': 7839866231326600499,
                                         'intent_preferences': {
                                           'solution_articles_enabled': true,
                                           'service_items_enabled': true
                                         },
                                         'markdown_text': 'I have printer issues'
                                       },
                                       'responses': [{
                                                       'intent_type': intent_type,
                                                       'nlu_intent': 'service_items',
                                                       'intent_meta': {
                                                         'service_item_id': item_id,
                                                         'fields': [
                                                           {
                                                             'name': 'employee_first_name',
                                                             'value': 'Surya'
                                                           },
                                                           {
                                                             'name': 'employee_last_name',
                                                             'value': 'G'
                                                           },
                                                           {
                                                             'name': 'job_title',
                                                             'value': 'Manager'
                                                           }
                                                         ]
                                                       }
                                                     }],
                                       'id': 'slack'
                                     })
  end

  def item_double(complex: false, private_item: false)
    double('Item', name: 'Sample', id: 1, display_id: 1, catalog_item_url: 'https://localhost.freshservice-dev.com/catalog/items/1', va_complex_form?: complex, private_item?: private_item)
  end

  def validator_double
    double('Validator', valid_fields: [
      {
        'name' => 'employee_first_name',
        'value' => 'Surya'
      },
      {
        'name' => 'employee_last_name',
        'value' => 'G'
      },
      {
        'name' => 'job_title',
        'value' => 'Manager'
      }
    ])
  end

  describe '#call' do
    context 'when item is not present' do
      it 'calls unknown handler and posts item not found message' do
        @agent.make_current
        input_params = params(nil, scope: 'DM', intent_type: 'create_service_request_complex_form')
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: input_params).and_return(validator_double)
        allow(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form_intent?).and_return(true)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:new).with(params: input_params.merge({ message: I18n.t('answer_bot.templates.item_not_found'), hide_feedback_buttons: true })).and_return(double('UnknownIntent', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill.new(params: input_params).call
      end
    end

    context 'when item is not present' do
      context 'when scope is GROUP' do
        context 'when item is complex' do
          context 'when multiturn_support_in_slack_channel is enabled' do
            it 'calls public handler and posts complex form in channel' do
              @agent.make_current
              item = item_double(complex: true, private_item: false)
              input_params = params(item.id, scope: 'GROUP', intent_type: 'create_service_request_complex_form')
              allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
              allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: input_params).and_return(validator_double)
              expect_any_instance_of(Account).to receive(:catalog_items).and_return(double('catalog_items', find_by: item))
              allow(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form_intent?).and_return(true)
              expect(ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PublicHandler).to receive(:new).with(params: input_params).and_return(double('PrivateHandler', call: 'success'))
              ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill.new(params: input_params).call
            end
          end

          context 'when multiturn_support_in_slack_channel is not enabled' do
            it 'calls private handler and posts complex form in DM' do
              @agent.make_current
              item = item_double(complex: true)
              input_params = params(item.id, scope: 'GROUP', intent_type: 'create_service_request_complex_form')
              allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(false)
              allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: input_params).and_return(validator_double)
              expect_any_instance_of(Account).to receive(:catalog_items).and_return(double('catalog_items', find_by: item))
              allow(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form_intent?).and_return(true)
              expect(ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler).to receive(:new).with(params: input_params).and_return(double('PrivateHandler', call: 'success'))
              ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill.new(params: input_params).call
            end
          end
        end

        context 'when item is simple' do
          context 'when multiturn_support_in_slack_channel is enabled' do
            it 'calls private handler and posts complex form in DM' do
              @agent.make_current
              item = item_double(complex: false)
              input_params = params(item.id, scope: 'GROUP')
              allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
              allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: input_params).and_return(validator_double)
              expect_any_instance_of(Account).to receive(:catalog_items).and_return(double('catalog_items', find_by: item))
              allow(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form_intent?).and_return(true)
              expect(ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler).to receive(:new).with(params: input_params).and_return(double('PrivateHandler', call: 'success'))
              ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill.new(params: input_params).call
            end
          end
        end
      end

      context 'when scope is DM' do
        it 'calls private handler and posts form in DM' do
          @agent.make_current
          item = item_double(complex: true)
          input_params = params(item.id, scope: 'DM', intent_type: 'create_service_request_complex_form')
          allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: input_params).and_return(validator_double)
          expect_any_instance_of(Account).to receive(:catalog_items).and_return(double('catalog_items', find_by: item))
          allow(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form_intent?).and_return(true)
          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler).to receive(:new).with(params: input_params).and_return(double('PrivateHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill.new(params: input_params).call
        end
      end
      context 'when mee_channel_form_filling_disabled is true and scope is GROUP' do
        it 'returns false for private? and calls public handler' do
          @agent.make_current
          item = item_double(complex: true, private_item: false)
          input_params = params(item.id, scope: 'GROUP', intent_type: 'create_service_request_complex_form')

          allow_any_instance_of(Account).to receive(:mee_channel_form_filling_disabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:catalog_items).and_return(double('catalog_items', find_by: item))
          allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: input_params).and_return(validator_double)
          allow(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form_intent?).and_return(true)

          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PublicHandler)
          .to receive(:new).with(params: input_params)
          .and_return(double('PublicHandler', call: 'success'))

          ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill.new(params: input_params).call
        end
      end
    end
  end
end
