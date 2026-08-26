# frozen_string_literal: true

require 'spec_helper'
require_relative '../solution_articles_params_helpers'
require_relative 'hybrid/hybrid_intent_payload_helper'
require_relative '../service_items_params_helpers'
require_relative '../hybrid_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent do
  include HybridParamsHelpers
  include SolutionArticlesParamsHelpers
  include ServiceItemsParamsHelpers
  include HybridIntentPayloadHelper
  include Catalog::ItemHelper
  include SolutionsHelper

  RESPONSE_INTENT_HYBRID = %i(excluded_article_ids excluded_item_ids solution_articles service_items feedback_meta feedback_controls read_full_article few_results_related_to_query above_doesnt_help_you_can_try raise_a_ticket place_request more_solution_articles more_service_items search_on_portal show_more_solution_articles show_more_service_items service_items_count solution_articles_count account_domain )
  def hybrid_intent_params(payload: nil, visibility: :anyone, articles: nil, articles_size: 3, items: nil, items_size: 3, group_visibility: nil)
    payload || intent_meta_hybrid(articles: articles || create_articles(visibility: visibility, size: articles_size), items: items || create_service_items(visibility: visibility, size: items_size, group_visibility: group_visibility))
  end

  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  context 'when articles and items are visible to user post acl'  do
    it 'calls the private handler when scope is DM' do
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler).to receive(:call).and_return('private success')
      # stub
      @agent.make_current
      hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent.new(params: payload(hybrid_intent_params))
      expect(hybrid_intent_handler.call).to eq('private success')
    end

    it 'calls the public handler when scope is GROUP' do
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler).to receive(:call).and_return('public success')
      # stub
      @agent.make_current
      hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent.new(params: payload(hybrid_intent_params, scope: 'GROUP'))
      expect(hybrid_intent_handler.call).to eq('public success')
    end

    it 'calls the private handler when scope is GROUP and private articles are present' do
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler).to receive(:call).and_return('private success')
      # stub
      @agent.make_current
      hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent.new(params: payload(hybrid_intent_params(visibility: :agents), scope: 'GROUP'))
      expect(hybrid_intent_handler.call).to eq('private success')
    end

    it 'posts acl feedback to freddy when some results are affected by acl' do
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler).to receive(:call).and_return('private success')
      add_new_user(@account).make_current
      visible_article = new_article(visibility: :anyone)
      invisible_article = new_article(visibility: :agents)
      service_items = create_service_items(size: 1, group_visibility: 4)
      hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent.new(params: payload(hybrid_intent_params(articles: [visible_article, invisible_article], items: service_items)))
      job = Sidekiq::Queues.jobs_by_queue["to_fresh_pipe_trial"]
      expect( job.size == 1 )
      expect(hybrid_intent_handler.call).to eq('private success')
    end
  end

  context 'when only articles are visible to user post acl' do
    it 'calls solution articles intent' do
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent).to receive(:result_items).and_return(Catalog::Item.none)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent).to receive(:call).and_return('solution article intent success')
      hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent.new(params: payload(hybrid_intent_params))
      expect(hybrid_intent_handler.call).to eq('solution article intent success')
    end
  end

  context 'when only items are visible to user post acl' do
    it 'calls service items intent' do
      @agent.make_current
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent).to receive(:result_articles).and_return(Solution::Article.none)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent).to receive(:call).and_return('service items intent success')
      hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent.new(params: payload(hybrid_intent_params))
      expect(hybrid_intent_handler.call).to eq('service items intent success')
    end
  end

  context 'when all results are not visible to user post acl' do
    it 'calls unknown intent and posts acl feedback to freddy' do
      @agent.make_current
      stub_request(:post, "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages").to_return(body: {}.to_json, status: 200)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent).to receive(:result_articles).and_return(Solution::Article.none)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent).to receive(:result_items).and_return(Catalog::Item.none)
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent).to receive(:call).and_return('unknown intent success')
      hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent.new(params: payload(hybrid_intent_params))
      job = Sidekiq::Queues.jobs_by_queue["to_fresh_pipe_trial"]
      expect( job.size == 1 )
      expect(hybrid_intent_handler.call).to eq('unknown intent success')
    end
  end
end
