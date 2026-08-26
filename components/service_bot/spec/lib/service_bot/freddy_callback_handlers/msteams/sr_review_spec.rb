# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SrReview do
  include Catalog::ItemHelper
  def create_catalog_item_with_custom_fields(visibility)
    category = create_service_category
    new_item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[visibility], agent_group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[visibility])
    item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({type: type }) }
    new_item.fields = item_fields
    new_item.save
    new_item
  end

  def new_params(item, scope = 'DM')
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
        "channel_type": "Msteams",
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
      "id": "Msteams"
    })
  end

  describe '#call' do
    context 'when validation succeeds for DM scope' do
      it 'posts the review message to Msteams' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields(:group_level)
        params = new_params(item)
        allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.')
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(double('Validator', valid?: true, valid_label_field_values:
          [{name: 'sample', value: 'test', label: 'Sample'},
           {name: 'sample1', value: 'test', label: 'Sample1'}
          ]))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PrivateHandler).to receive(:new).with(params: params).and_return(double('PrivateHandler', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SrReview.new(params: params).call
      end
    end

    context 'when validation succeeds for Group scope' do
      it 'posts the review message to Msteams' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields(:all_agents)
        params = new_params(item, 'GROUP')
        allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.')
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(double('Validator', valid?: true, valid_label_field_values:
          [{name: 'sample', value: 'test', label: 'Sample'},
           {name: 'sample1', value: 'test', label: 'Sample1'}
          ]))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PublicHandler).to receive(:new).with(params: params).and_return(double('PublicHandler', call: 'success'))
        ServiceBot::FreddyCallbackHandlers::Msteams::SrReview.new(params: params).call
      end
    end

    context 'when validation fails' do
      it 'posts feedback to Msteams and calls partial form fill' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields(:all_agents)
        params = new_params(item)
        expected_feedback_payload = { trace_id: nil, params: params }
        allow(ServiceBot::Freddy::Feedback::ValidationFailure).to receive(:new).with(expected_feedback_payload).and_return(double('Feedback', call: 'success'))
        allow(ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill).to receive(:new).with(params: params).and_return(double('PartialFormFill', call: 'success'))
        allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params).and_return(double('Validator', valid?: false))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::SrReview.new(params: params).call).to eq('success')
      end
    end
  end
end
