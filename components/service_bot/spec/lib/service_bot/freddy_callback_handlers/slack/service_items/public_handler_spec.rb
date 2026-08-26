# frozen_string_literal: true
require 'spec_helper'
require_relative '../../../../service_bot/freddy_callback_handlers/service_items_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler do
  include ServiceItemsParamsHelpers

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  def service_items_in_group_scope(item)
    {"text" => "Here are a few service item(s) related to your query", "blocks" => [{"type" => "section", "text" => {"type" => "mrkdwn", "text" => "*Here are a few service item(s) related to your query*"}}, {"type" => "divider"}, {"type" => "section", "text" => {"type" => "mrkdwn", "text" => ":package: <https://localhost.freshgenie.com/support/catalog/items/#{item[:display_id]}?trace_id= |*#{item.name}*>\n\n #{item.short_description} "}, "accessory" => {"type" => "image", "image_url" => "https://www.google.com", "alt_text" => "#{item.name}"}}, {"type" => "actions", "elements" => [{"type" => "button", "text" => {"type" => "plain_text", "text" => "Place Request"}, "style" => "primary", "action_id" => "{\"action_id\":\"FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP\",\"display_id\":#{item[:display_id]}}", "value" => "{\"action_id\":\"FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP\",\"display_id\":#{item[:display_id]},\"parent_thread_id\":null,\"trace_id\":null,\"group_id\":null,\"conversation_id\":null}"}]}, {"type" => "divider"}]}
  end

  def feedback_controls_in_group_scope(item)
    {is_markdown: false, visible_to: "rehaan.haider@freshworks.com", body: {"SLACK" => {"blocks" => [{"type" => "section", "text" => {"type" => "mrkdwn", "text" => "*If above doesn't help, you can also try below options:*"}}, {"type" => "actions", "elements" => [{"type" => "button", "text" => {"type" => "plain_text", "emoji" => true, "text" => "Search solution articles"}, "value" => "{\"group_id\":null,\"parent_thread_id\":null,\"trace_id\":null,\"query_text\":\"adobe indesign\",\"is_helpful\":false,\"conversation_id\":null,\"freddy_ui_action\":\"search_solution_article\",\"event_type\":\"message_received\",\"markdown_text\":null}", "action_id" => "FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_GROUP"}, {"type" => "button", "text" => {"type" => "plain_text", "text" => "Search on portal ↗️", "emoji" => true}, "url" => "https://localhost.freshgenie.com/support/search?feedback_property=catalog_items&term=adobe+indesign"}, {"type" => "button", "text" => {"type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket"}, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":null,\"parent_thread_id\":null,\"trace_id\":null,\"query_text\":\"adobe indesign\",\"is_helpful\":false,\"ask_feedback\":true,\"conversation_id\":null,\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP"}]}]}}, realm: "slack", realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: nil}
  end

  context 'calling public handler' do
    it 'when service items after acl is greater than 3' do
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler).to receive(:post_item_suggestions_in_channel).once
      items = create_service_items(size: 5)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler.new(
        items: items,
        params: intent_payload(scope: 'GROUP')
      )
      result_items = public_handler.send(:suggested_items)
      expect(result_items.size).to eq(3)
      public_handler.call
    end

    it 'when service items after acl is less than equal 3' do
      expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler).to receive(:post_item_suggestions_in_channel).once
      items = create_service_items(size: 2)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler.new(
        items: items,
        params: intent_payload(scope: 'GROUP')
      )
      result_items = public_handler.send(:suggested_items)
      expect(result_items.size).to eq(2)
      public_handler.call
    end
  end

  context 'When service items are present' do
    it 'should return service item in group scope' do
      allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return("https://www.google.com")
      items = create_service_items(size: 1)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler.new(
        items: items,
        params: intent_payload(scope: 'GROUP')
      )
      service_item_view = public_handler.send(:post_item_suggestions_payload).dig(:body, "SLACK")
      expect(service_item_view).to eq(service_items_in_group_scope( items[0]))
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: feedback_controls_in_group_scope(items[0])).once
      public_handler.call
    end

    it 'posts service item suggestions, feedback controls payload successfully to channels' do
      Sidekiq::Testing.inline! do
        save_count = 0
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
          save_count = save_count + 1
        end
        items = create_service_items(size: 1)
        ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler.new(
          items: items,
          params: intent_payload(scope: 'GROUP')
        ).call
        expect(save_count).to eq(2)
      end
    end

    context 'when slack_group_streaming is enabled' do
      it 'uses streaming handler to post item suggestions' do
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        items = create_service_items(size: 1)
        public_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler.new(
          items: items,
          params: intent_payload(scope: 'GROUP')
        )
        expect(public_handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
        allow(SidekiqWorker).to receive(:enqueue)
        public_handler.call
      end
    end
  end

  describe '#reply_text' do
    it 'includes service items when items_to_display is present' do
      items = create_service_items(size: 3)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler.new(
        items: items,
        params: intent_payload(scope: 'GROUP')
      )
      reply = public_handler.send(:reply_text)
      expect(reply).to be_present
      expect(reply).to include('service item')
    end

    it 'handles empty items_to_display' do
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::ServiceItems::PublicHandler.new(
        items: [],
        params: intent_payload(scope: 'GROUP')
      )
      reply = public_handler.send(:reply_text)
      expect(reply).to be_present
    end
  end
end
