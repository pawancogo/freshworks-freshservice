# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PublicHandler do
  include Catalog::ItemHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def create_catalog_item_with_custom_fields
    category = create_service_category
    new_item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
    new_item.fields = item_fields
    new_item.save
    new_item
  end

  def response
    { is_markdown: true, body: { "MSTEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Please check if I've accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.", "wrap" => true }, { "type" => "TextBlock", "text" => "**Sample**", "wrap" => true }, { "type" => "TextBlock", "text" => "test", "wrap" => true }, { "type" => "TextBlock", "text" => "**Sample1**", "wrap" => true }, { "type" => "TextBlock", "text" => "test", "wrap" => true }] }] } } }, realm: "msteams", realm_thread_id: "122.333.33", group_id: "1234", act_as: "bot" }
  end

  def params(item)
    ActionController::Parameters.new({
                                       "channel_context": {
                                         "user_email": User.current.email,
                                         "account_id": Account.current.id,
                                         "request_id": "84c74a78-1cd9-400c-ab8d-32b5ffecba89",
                                         "portal_id": 1000009755,
                                         "fs_request_id": "de1fa083-b104-4a3d-8824-d8b083d5b851",
                                         "user_id": 1000128284,
                                         "event_type": "message_received",
                                         "scope": 'GROUP',
                                         "channel_type": "Msteams",
                                         "channel_id": 7839866231326600499,
                                         "group_id": "1234",
                                         "channel_thread_id": "122.333.33",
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
    it 'posts review message to channel' do
      item = create_catalog_item_with_custom_fields
      allow(ServiceBot::ViewHelper).to receive(:random_description).and_return('Please check if I\'ve accurately documented everything for your mlsxabjcg21rj3iegin5cth3vp1mwz 1689774218 request. Inform me of any necessary corrections.')
      allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(params: params(item)).and_return(double('Validator', valid?: true, valid_label_field_values:
        [{ name: 'sample', value: 'test', label: 'Sample' },
         { name: 'sample1', value: 'test', label: 'Sample1' }
        ]))
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
      ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PublicHandler.new(params: params(item)).call
    end
  end
end
