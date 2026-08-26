# frozen_string_literal: true

require 'spec_helper'
require_relative '../../solution_articles_params_helpers'
require_relative 'hybrid_intent_payload_helper'
require_relative '../../service_items_params_helpers'
require_relative '../../hybrid_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler do
  include HybridParamsHelpers
  include SolutionArticlesParamsHelpers
  include ServiceItemsParamsHelpers
  include HybridIntentPayloadHelper
  include Catalog::ItemHelper
  include SolutionsHelper

  def hybrid_intent_params(payload: nil, visibility: :anyone, articles: nil, articles_size: 3, items: nil, items_size: 3, group_visibility: nil)
    payload || intent_meta_hybrid(articles: articles || create_articles(visibility: visibility, size: articles_size), items: items || create_service_items(visibility: visibility, size: items_size, group_visibility: group_visibility))
  end

  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  it 'returns the mixed response with articles shown is less than articles remaining and items shown is less than items remaining' do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
    @agent.make_current
    input_articles = create_articles(size: 5)
    input_service_items = create_service_items(size: 5)
    private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
      articles: input_articles,
      items: input_service_items,
      hybrid_results: { solution_articles: input_articles[0, 3], service_items: [] },
      params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items)))
    dm_payload = private_handler.send(:hybrid_suggestions)
    allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
    expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: feedback_controls_expected_response(input_articles)).once
    private_handler.call
    expect(dm_payload[:articles].size).to eq(3)
    expect(dm_payload[:items].size).to eq(0)
    expect(dm_payload[:feedback_controls][:more_solution_articles]).to be true
    expect(dm_payload[:feedback_controls][:more_service_items]).to be true
    expect(dm_payload[:feedback_controls][:search_on_portal]).to be false
    expect(dm_payload[:excluded_article_ids].size).to eq(3)
    expect(dm_payload[:excluded_item_ids].size).to eq(0)
  end

  it 'posts hybrid suggestions, feedback controls payload successfully to channels' do
    Sidekiq::Testing.inline! do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      @agent.make_current
      input_articles = create_articles(size: 5)
      input_service_items = create_service_items(size: 5)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
        articles: input_articles,
        items: input_service_items,
        hybrid_results: { solution_articles: input_articles[0, 3], service_items: [] },
        params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items)))
      save_count = 0
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
        save_count = save_count + 1
      end
      public_handler.call
      expect(save_count).to eq(2)
    end
  end

  it 'return the mixed response with articles shown equal to articles remaining and items shown is less than items remaining' do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
    @agent.make_current
    input_articles = create_articles(size: 1)
    input_service_items = create_service_items(size: 5)
    public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
      articles: input_articles,
      items: input_service_items,
      hybrid_results: { solution_articles: input_articles[0, 1], service_items: input_service_items[0, 2] },
      params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items))
    )
    dm_payload = public_handler.send(:hybrid_suggestions)
    public_handler.call
    expect(dm_payload[:articles].size).to eq(1)
    expect(dm_payload[:items].size).to eq(2)
    expect(dm_payload[:feedback_controls][:more_solution_articles]).to be false
    expect(dm_payload[:feedback_controls][:more_service_items]).to be true
    expect(dm_payload[:feedback_controls][:search_on_portal]).to be true
    expect(dm_payload[:excluded_article_ids].size).to eq(1)
    expect(dm_payload[:excluded_item_ids].size).to eq(2)

  end

  it 'return the mixed response with articles shown equal to articles remaining and items shown equal to items remaining' do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
    @agent.make_current
    input_articles = create_articles(size: 1)
    input_service_items = create_service_items(size: 2)
    public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
      articles: input_articles,
      items: input_service_items,
      hybrid_results: { solution_articles: input_articles[0, 1], service_items: input_service_items[0, 2] },
      params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items))
    )
    dm_payload = public_handler.send(:hybrid_suggestions)
    public_handler.call
    expect(dm_payload[:articles].size).to eq(1)
    expect(dm_payload[:items].size).to eq(2)
    expect(dm_payload[:feedback_controls][:more_solution_articles]).to be false
    expect(dm_payload[:feedback_controls][:more_service_items]).to be false
    expect(dm_payload[:feedback_controls][:search_on_portal]).to be true
    expect(dm_payload[:excluded_article_ids].size).to eq(1)
    expect(dm_payload[:excluded_item_ids].size).to eq(2)

  end

  it 'return the mixed response with articles shown less than articles remaining and items shown equal to items remaining' do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
    @agent.make_current
    input_articles = create_articles(size: 4)
    input_service_items = create_service_items(size: 2)
    input_payload = intent_meta_hybrid(articles: input_articles)
    input_payload = intent_meta_hybrid(items: input_service_items) + input_payload
    public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
      articles: input_articles,
      items: input_service_items,
      hybrid_results: { solution_articles: input_articles[0, 1], service_items: input_service_items[0, 2] },
      params: payload(hybrid_intent_params(payload: input_payload))
    )
    dm_payload = public_handler.send(:hybrid_suggestions)
    public_handler.call
    expect(dm_payload[:articles].size).to eq(1)
    expect(dm_payload[:items].size).to eq(2)
    expect(dm_payload[:feedback_controls][:more_solution_articles]).to be true
    expect(dm_payload[:feedback_controls][:more_service_items]).to be false
    expect(dm_payload[:feedback_controls][:search_on_portal]).to be true
    expect(dm_payload[:excluded_article_ids].size).to eq(1)
    expect(dm_payload[:excluded_item_ids].size).to eq(2)
  end

  context 'validate excluded results' do
    it 'excludes acl results and results shown' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      add_new_user(@account).make_current
      visible_article = new_article(visibility: :anyone)
      invisible_article = new_article(visibility: :agents)
      input_service_items = create_service_items(size: 2)
      input_articles = [visible_article, invisible_article]
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
        articles: [visible_article],
        items: input_service_items,
        hybrid_results: { solution_articles: input_articles[0, 1], service_items: input_service_items[0, 2] },
        params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items))
      )
      dm_payload = public_handler.send(:hybrid_suggestions)
      public_handler.call
      expect(dm_payload[:excluded_article_ids].size).to eq(2)
      expect(dm_payload[:excluded_article_ids]).to include(invisible_article[:id], visible_article[:id])
      expect(dm_payload[:excluded_item_ids].size).to eq(2)
      expect(dm_payload[:excluded_item_ids]).to include *input_service_items.collect(&:id)
    end
  end

  context 'when slack_group_streaming is enabled' do
    it 'uses streaming handler to post hybrid suggestions' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      @agent.make_current
      input_articles = create_articles(size: 2)
      input_service_items = create_service_items(size: 2)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
        articles: input_articles,
        items: input_service_items,
        hybrid_results: { solution_articles: input_articles, service_items: input_service_items },
        params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items))
      )
      expect(public_handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).once
      allow(SidekiqWorker).to receive(:enqueue)
      public_handler.call
    end
  end

  def feedback_controls_expected_response(input_articles)
    excluded_article_ids = "[#{input_articles[0].id},#{input_articles[1].id},#{input_articles[2].id}]"
    { is_markdown: false, visible_to: "sample@freshservice.com", body: { "SLACK" => { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*If above doesn't help, you can also try below options:*" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "📖​  More solution articles" }, "value" => "{\"group_id\":null,\"parent_thread_id\":null,\"trace_id\":\"214fa05d-392e-4281-a9f9-21f5d708d8be\",\"query_text\":\"printer issues\",\"is_helpful\":false,\"excluded_ids\":#{excluded_article_ids},\"conversation_id\":\"0c48141d-7d3b-47d5-9cdf-6d6803227e8a\",\"freddy_ui_action\":\"search_solution_article\",\"event_type\":\"message_received\",\"markdown_text\":\"VPN Issues <FC_EMAIL:sample@freshservice.com>\"}", "action_id" => "FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_GROUP" }, { "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "📦  More service items" }, "value" => "{\"group_id\":null,\"parent_thread_id\":null,\"trace_id\":\"214fa05d-392e-4281-a9f9-21f5d708d8be\",\"query_text\":\"printer issues\",\"is_helpful\":false,\"excluded_ids\":[],\"conversation_id\":\"0c48141d-7d3b-47d5-9cdf-6d6803227e8a\",\"freddy_ui_action\":\"search_service_item\",\"event_type\":\"message_received\",\"markdown_text\":\"VPN Issues <FC_EMAIL:sample@freshservice.com>\"}", "action_id" => "FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_GROUP" }, { "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Raise a Ticket" }, "value" => "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":null,\"parent_thread_id\":null,\"trace_id\":\"214fa05d-392e-4281-a9f9-21f5d708d8be\",\"query_text\":\"printer issues\",\"is_helpful\":false,\"ask_feedback\":true,\"conversation_id\":\"0c48141d-7d3b-47d5-9cdf-6d6803227e8a\",\"ext_channel_id\":null,\"channel_unique_id\":\"ABCD1234\"}", "action_id" => "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP" }] }] } }, realm: "slack", realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: nil }
  end

  describe '#reply_text' do
    it 'includes articles when result_articles is present' do
      @agent.make_current
      input_articles = create_articles(size: 3)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
        articles: input_articles,
        items: [],
        hybrid_results: { solution_articles: input_articles },
        params: payload(hybrid_intent_params(articles: input_articles, items: []))
      )
      reply = public_handler.send(:reply_text)
      expect(reply).to be_present
    end

    it 'handles nil hybrid_results for solution_articles with safe navigation' do
      @agent.make_current
      input_articles = create_articles(size: 5)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
        articles: input_articles,
        items: [],
        hybrid_results: { solution_articles: nil },
        params: payload(hybrid_intent_params(articles: input_articles, items: []))
      )
      expect { public_handler.send(:reply_text) }.not_to raise_error
    end

    it 'includes service items when result_items is present' do
      @agent.make_current
      input_items = create_service_items(size: 3)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
        articles: [],
        items: input_items,
        hybrid_results: { service_items: input_items },
        params: payload(hybrid_intent_params(articles: [], items: input_items))
      )
      reply = public_handler.send(:reply_text)
      expect(reply).to be_present
    end

    it 'handles nil hybrid_results for service_items with safe navigation' do
      @agent.make_current
      input_items = create_service_items(size: 5)
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
        articles: [],
        items: input_items,
        hybrid_results: { service_items: nil },
        params: payload(hybrid_intent_params(articles: [], items: input_items))
      )
      expect { public_handler.send(:reply_text) }.not_to raise_error
    end

    it 'handles empty result_articles and result_items' do
      @agent.make_current
      public_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler.new(
        articles: [],
        items: [],
        hybrid_results: {},
        params: payload(hybrid_intent_params(articles: [], items: []))
      )
      reply = public_handler.send(:reply_text)
      expect(reply).to be_present
    end
  end
end
