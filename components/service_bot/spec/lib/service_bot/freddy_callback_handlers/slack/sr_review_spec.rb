# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SrReview do
  include Catalog::ItemHelper

  def create_catalog_item_with_custom_fields
    category = create_service_category
    new_item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
    new_item.fields = item_fields
    new_item.save
    new_item
  end

  def new_params(item, scope: 'DM')
    ActionController::Parameters.new({
                                       "channel_context": {
                                         "user_email": "gnanasuriyan.gnanaoli@freshworks.com",
                                         "account_id": 3432,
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
                                                       "intent_type": "review_service_request",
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
                                                             "name": "employee_last_name",
                                                             "value": "G"
                                                           },
                                                           {
                                                             "name": "job_title",
                                                             "value": "Manager"
                                                           }
                                                         ]
                                                       }
                                                     }],
                                       "id": "slack",
                                       "context_switch_message": nil
                                     })
  end

  describe '#call' do

    context 'when validation fails' do
      it 'posts feedback to slack and calls partial form fill' do
        item = create_catalog_item_with_custom_fields
        params = new_params(item)
        expected_feedback_payload = { trace_id: nil, params: params }
        allow(ServiceBot::Freddy::Feedback::ValidationFailure).to receive(:new).with(expected_feedback_payload).and_return(double('Feedback', call: 'success'))
        allow(ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill).to receive(:new).with(params: params).and_return(double('PartialFormFill', call: 'success'))
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(double('Validator', valid?: false))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrReview.new(params: params).call).to eq('success')
      end
    end

    context 'when scope is GROUP' do
      context 'when multiturn_support_in_slack_channel is enabled' do
        it 'calls Public handler' do
          @agent.make_current
          params = new_params(create_catalog_item_with_custom_fields, scope: 'GROUP')
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(double('Validator', valid?: true, valid_label_field_values:
            [{ name: 'sample', value: 'test', label: 'Sample' },
             { name: 'sample1', value: 'test', label: 'Sample1' }
            ]))
          allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PublicHandler).to receive(:new).with(params: params).and_return(double('PrivateHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Slack::SrReview.new(params: params).call
        end
      end

      context 'when multiturn_support_in_slack_channel is not enabled' do
        it 'calls Private handler' do
          @agent.make_current
          params = new_params(create_catalog_item_with_custom_fields, scope: 'GROUP')
          allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(false)
          allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(double('Validator', valid?: true, valid_label_field_values:
            [{ name: 'sample', value: 'test', label: 'Sample' },
             { name: 'sample1', value: 'test', label: 'Sample1' }
            ]))
          expect(ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler).to receive(:new).with(params: params).and_return(double('PrivateHandler', call: 'success'))
          ServiceBot::FreddyCallbackHandlers::Slack::SrReview.new(params: params).call
        end
      end
    end

    context 'when mee_channel_form_filling_disabled and scope is GROUP' do
      it 'returns false for private? and calls Public handler' do
        @agent.make_current
        params = new_params(create_catalog_item_with_custom_fields, scope: 'GROUP')

        allow(ServiceBot::ServiceRequestFieldValidator)
        .to receive(:new).with(params: params)
        .and_return(double('Validator', valid?: true, valid_label_field_values:
          [{ name: 'sample', value: 'test', label: 'Sample' },
           { name: 'sample1', value: 'test', label: 'Sample1' }]
           ))

        allow_any_instance_of(Account).to receive(:mee_channel_form_filling_disabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)

        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PublicHandler)
        .to receive(:new).with(params: params)
        .and_return(double('PublicHandler', call: 'success'))

        ServiceBot::FreddyCallbackHandlers::Slack::SrReview.new(params: params).call
      end
    end

    context 'when scope is DM' do
      it 'calls Private handler' do
        @agent.make_current
        params = new_params(create_catalog_item_with_custom_fields, scope: 'DM')
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(double('Validator', valid?: true, valid_label_field_values:
          [{ name: 'sample', value: 'test', label: 'Sample' },
           { name: 'sample1', value: 'test', label: 'Sample1' }
          ]))
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler).to receive(:new).with(params: params).and_return(double('PrivateHandler', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Slack::SrReview.new(params: params).call
      end
    end
  end
end
