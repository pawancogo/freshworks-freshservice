# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PublicHandler do
  include Catalog::ItemHelper

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(options)
    {
      "channel_context": {
        "user_email": "gnanasuriyan.gnanaoli@freshworks.com",
        "account_id": 3432,
        "request_id": "84c74a78-1cd9-400c-ab8d-32b5ffecba89",
        "portal_id": 1000009755,
        "fs_request_id": "de1fa083-b104-4a3d-8824-d8b083d5b851",
        "user_id": 1000128284,
        "event_type": "message_received",
        "scope": options[:scope] || 'DM',
        "channel_type": "SLACK",
        "channel_id": 7839866231326600499,
        "intent_preferences": {
          "solution_articles_enabled": true,
          "service_items_enabled": true
        },
        'group_id': options[:group_id],
        'channel_thread_id': options[:channel_thread_id],
        "markdown_text": "I have printer issues"
      },
      "responses": [{
                      "intent_type": "review_service_request",
                      "nlu_intent": "service_items",
                      "intent_meta": {
                        "service_item_id": options[:item].id,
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
    }.with_indifferent_access
  end

  describe '#call' do

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post review message' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        category = create_service_category
        item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
        item.fields = item_fields
        item.save
        payload = params({ scope: 'GROUP', group_id: '1222', channel_thread_id: '122.33334', item: item })
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PublicHandler.new(params: payload)
        expect(handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
        handler.call
      end
    end
  end

  describe '#reply_text' do
    context 'when has_fields is true' do
      it 'includes field map when label_value_map is present' do
        category = create_service_category
        item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        item_fields = [:custom_text, :custom_dropdown].map { |type| get_field({ type: type }) }
        item.fields = item_fields
        item.save
        payload = params({ scope: 'GROUP', group_id: '1222', item: item })
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PublicHandler.new(params: payload)
        allow(handler).to receive(:template_params).and_return({
          has_fields: true,
          item_name: item.name,
          label_value_map: [{ label: 'Field1', value: 'Value1' }, { label: 'Field2', value: 'Value2' }]
        })
        reply = handler.send(:reply_text)
        expect(reply).to be_present
        expect(reply).to include('Field1')
      end

      it 'handles empty label_value_map' do
        category = create_service_category
        item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        payload = params({ scope: 'GROUP', group_id: '1222', item: item })
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PublicHandler.new(params: payload)
        allow(handler).to receive(:template_params).and_return({
          has_fields: true,
          item_name: item.name,
          label_value_map: nil
        })
        reply = handler.send(:reply_text)
        expect(reply).to be_present
      end
    end

    context 'when has_fields is false' do
      it 'shows confirmation message' do
        category = create_service_category
        item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        payload = params({ scope: 'GROUP', group_id: '1222', item: item })
        handler = ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PublicHandler.new(params: payload)
        allow(handler).to receive(:template_params).and_return({
          has_fields: false,
          item_name: item.name
        })
        reply = handler.send(:reply_text)
        expect(reply).to be_present
        expect(reply).to include(item.name)
      end
    end
  end
end
