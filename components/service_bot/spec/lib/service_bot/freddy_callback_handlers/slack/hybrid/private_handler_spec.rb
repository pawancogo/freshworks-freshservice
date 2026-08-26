# frozen_string_literal: true

require 'spec_helper'
require_relative '../../solution_articles_params_helpers'
require_relative 'hybrid_intent_payload_helper'
require_relative '../../service_items_params_helpers'
require_relative '../../hybrid_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler do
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
    private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
      articles: input_articles,
      items: input_service_items,
      hybrid_results: { solution_articles: input_articles[0, 3], service_items: [] },
      params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items)))
    template_params = private_handler.send(:hybrid_suggestions)
    expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
    private_handler.call

    expect(template_params[:articles].size).to eq(3)
    expect(template_params[:items].size).to eq(0)
    expect(template_params[:feedback_controls][:more_solution_articles]).to be true
    expect(template_params[:feedback_controls][:more_service_items]).to be true
    expect(template_params[:feedback_controls][:search_on_portal]).to be false
    expect(template_params[:excluded_article_ids].size).to eq(3)
    expect(template_params[:excluded_item_ids].size).to eq(0)
  end

  it 'return the mixed response with articles shown equal to articles remaining and items shown is less than items remaining' do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
    @agent.make_current
    input_articles = create_articles(size: 1)
    input_service_items = create_service_items(size: 5)
    private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
      articles: input_articles,
      items: input_service_items,
      hybrid_results: { solution_articles: input_articles[0, 1], service_items: input_service_items[0, 2] },
      params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items))
    )
    template_params = private_handler.send(:hybrid_suggestions)
    private_handler.call
    expect(template_params[:articles].size).to eq(1)
    expect(template_params[:items].size).to eq(2)
    expect(template_params[:feedback_controls][:more_solution_articles]).to be false
    expect(template_params[:feedback_controls][:more_service_items]).to be true
    expect(template_params[:feedback_controls][:search_on_portal]).to be true
    expect(template_params[:excluded_article_ids].size).to eq(1)
    expect(template_params[:excluded_item_ids].size).to eq(2)
  end

  it 'return the mixed response with articles shown equal to articles remaining and items shown equal to items remaining' do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
    @agent.make_current
    input_articles = create_articles(size: 1)
    input_service_items = create_service_items(size: 2)
    private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
      articles: input_articles,
      items: input_service_items,
      hybrid_results: { solution_articles: input_articles[0, 1], service_items: input_service_items[0, 2] },
      params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items))
    )
    template_params = private_handler.send(:hybrid_suggestions)
    private_handler.call
    expect(template_params[:articles].size).to eq(1)
    expect(template_params[:items].size).to eq(2)
    expect(template_params[:feedback_controls][:more_solution_articles]).to be false
    expect(template_params[:feedback_controls][:more_service_items]).to be false
    expect(template_params[:feedback_controls][:search_on_portal]).to be true
    expect(template_params[:excluded_article_ids].size).to eq(1)
    expect(template_params[:excluded_item_ids].size).to eq(2)
  end

  it 'return the mixed response with articles shown less than articles remaining and items shown equal to items remaining' do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
    @agent.make_current
    input_articles = create_articles(size: 4)
    input_service_items = create_service_items(size: 2)
    input_payload = intent_meta_hybrid(articles: input_articles)
    input_payload = intent_meta_hybrid(items: input_service_items) + input_payload
    private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
      articles: input_articles,
      items: input_service_items,
      hybrid_results: { solution_articles: input_articles[0, 1], service_items: input_service_items[0, 2] },
      params: payload(hybrid_intent_params(payload: input_payload))
    )
    template_params = private_handler.send(:hybrid_suggestions)
    private_handler.call
    expect(template_params[:articles].size).to eq(1)
    expect(template_params[:items].size).to eq(2)
    expect(template_params[:feedback_controls][:more_solution_articles]).to be true
    expect(template_params[:feedback_controls][:more_service_items]).to be false
    expect(template_params[:feedback_controls][:search_on_portal]).to be true
    expect(template_params[:excluded_article_ids].size).to eq(1)
    expect(template_params[:excluded_item_ids].size).to eq(2)
  end

  context 'validate excluded results' do
    it 'excludes acl results and results shown' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      add_new_user(@account).make_current
      visible_article = new_article(visibility: :anyone)
      invisible_article = new_article(visibility: :agents)
      input_service_items = create_service_items(size: 2)
      input_articles = [visible_article, invisible_article]
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
        articles: [visible_article],
        items: input_service_items,
        hybrid_results: { solution_articles: input_articles[0, 1], service_items: input_service_items[0, 2] },
        params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items))
      )
      template_params = private_handler.send(:hybrid_suggestions)
      private_handler.call
      expect(template_params[:excluded_article_ids].size).to eq(2)
      expect(template_params[:excluded_article_ids]).to include(invisible_article[:id], visible_article[:id])
      expect(template_params[:excluded_item_ids].size).to eq(2)
      expect(template_params[:excluded_item_ids]).to include *input_service_items.collect(&:id)
    end
  end

  it 'return the mixed response with markdown_text in payload' do
    @agent.make_current
    input_articles = create_articles(size: 1)
    input_service_items = create_service_items(size: 1)
    input_payload = intent_meta_hybrid(articles: input_articles)
    input_payload = intent_meta_hybrid(items: input_service_items) + input_payload
    private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
      articles: input_articles,
      items: input_service_items,
      hybrid_results: { solution_articles: input_articles[0, 1], service_items: input_service_items[0, 1] },
      params: payload(hybrid_intent_params(payload: input_payload))
    )
    template_params = private_handler.send(:hybrid_suggestions)
    expect(template_params[:markdown_text]).to eq('VPN Issues <FC_EMAIL:sample@freshservice.com>')
  end

  context 'when GROUP scope contains private articles' do
    it 'sends notification to channel to check DM and post results in DM' do
      @agent.make_current
      input_articles = create_articles(size: 5)
      input_service_items = create_service_items(size: 5)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
        articles: input_articles,
        items: input_service_items,
        hybrid_results: { solution_articles: input_articles[0, 3], service_items: [] },
        params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items, visibility: :agents), scope: 'GROUP'))
      save_count = 0
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
        save_count = save_count + 1
      end
      template_params = private_handler.send(:hybrid_suggestions)
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: go_to_app_button_expected_response).once
      private_handler.call
      expect(template_params[:articles].size).to eq(3)
      expect(template_params[:items].size).to eq(0)
      expect(template_params[:feedback_controls][:more_solution_articles]).to be true
      expect(template_params[:feedback_controls][:more_service_items]).to be true
      expect(template_params[:feedback_controls][:search_on_portal]).to be false
      expect(template_params[:excluded_article_ids].size).to eq(3)
      expect(template_params[:excluded_item_ids].size).to eq(0)
      expect(save_count).to eq(2)
    end
  end

  it 'posts ask user to check in DM payload, go to app button, hybrid suggestions successfully to channels' do
    Sidekiq::Testing.inline! do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      @agent.make_current
      input_articles = create_articles(size: 5)
      input_service_items = create_service_items(size: 5)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
        articles: input_articles,
        items: input_service_items,
        hybrid_results: { solution_articles: input_articles[0, 3], service_items: [] },
        params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items, visibility: :agents), scope: 'GROUP'))
      save_count = 0
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
        save_count = save_count + 1
      end
      private_handler.call
      expect(save_count).to eq(3)
    end
  end

  describe '#post_suggestions_to_dm' do
    it 'calls post_or_update_message if mee_slack_streaming is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler).to receive(:post_or_update_message).and_return('streaming success')
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
        articles: [],
        items: [],
        hybrid_results: { solution_articles: [], service_items: [] },
        params: payload(hybrid_intent_params(articles: [], items: []))
      )
      expect(private_handler.call).to eq('streaming success')
    end
  end

  context 'when slack_group_streaming is enabled' do
    it 'uses streaming handler to ask user to check dm' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
      @agent.make_current
      input_articles = create_articles(size: 1)
      input_service_items = create_service_items(size: 1)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
        articles: input_articles,
        items: input_service_items,
        hybrid_results: { solution_articles: input_articles, service_items: input_service_items },
        params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items), scope: 'GROUP')
      )
      expect(private_handler).to receive(:post_or_update_message).with(hash_including(realm: 'slack')).at_least(:once)
      allow(SidekiqWorker).to receive(:enqueue)
      private_handler.call
    end

    it 'uses channel_context when building check_dm_payload' do
      allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
      allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
      @agent.make_current
      input_articles = create_articles(size: 1)
      input_service_items = create_service_items(size: 1)
      private_handler = ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler.new(
        articles: input_articles,
        items: input_service_items,
        hybrid_results: { solution_articles: input_articles, service_items: input_service_items },
        params: payload(hybrid_intent_params(articles: input_articles, items: input_service_items), scope: 'GROUP')
      )
      allow(private_handler).to receive(:post_or_update_message)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(private_handler).to receive(:channel_context).and_call_original
      private_handler.call
      expect(private_handler).to have_received(:channel_context).at_least(:once)
    end
  end

  def go_to_app_button_expected_response
    { is_markdown: false, visible_to: "sample@freshservice.com", body: { "SLACK" => { "blocks" => [{ "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Go to app" }, "url" => "slack://app?&id=A01C7D95XFY&tab=messages" }] }] } }, realm: "slack", realm_thread_id: nil, realm_workspace_id: 'ABCD1234', reference_id: nil, group_id: nil }
  end
end
