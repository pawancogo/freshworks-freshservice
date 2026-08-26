# frozen_string_literal: true

require 'spec_helper'
require_relative '../solution_articles_params_helpers'
require_relative 'hybrid_intent_payload_helper'
require_relative '../service_items_params_helpers'
require_relative '../hybrid_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent do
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

  before do
    allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
    allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  context 'when results affected by ACL' do
    context 'when all results are not visible to freddy' do
      it 'render no results found because of acl and sends acl feedback to freddy' do
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:call).once
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent).to receive(:result_articles).and_return(Solution::Article.none)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent).to receive(:result_items).and_return(Catalog::Item.none)
        visible_article = new_article(visibility: :anyone)
        invisible_article = new_article(visibility: :agents)
        service_items = create_service_items(size: 1)
        add_new_user(@account).make_current
        hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent.new(params: payload(hybrid_intent_params(articles: [visible_article, invisible_article], items: service_items)))
        job = Sidekiq::Queues.jobs_by_queue["to_fresh_pipe_trial"]
        expect( job.size == 1 )
        hybrid_intent.call
      end
    end

    context 'clear intent post acl' do
      it 'renders solution articles template for sa intent' do
        add_new_user(@account).make_current
        visible_article = new_article(visibility: :anyone)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent).to receive(:result_articles).and_return(visible_article)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent).to receive(:result_items).and_return(Catalog::Item.none)
        hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent.new(params: payload(hybrid_intent_params(articles: [visible_article])))
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent).to receive(:call).once
        hybrid_intent.call
      end

      it 'renders service items template for si intent' do
        add_new_user(@account).make_current
        visible_article = new_article(visibility: :anyone)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent).to receive(:result_articles).and_return(Solution::Article.none)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent).to receive(:result_items).and_return(create_service_items(size: 2))
        hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent.new(params: payload(hybrid_intent_params(articles: [visible_article])))
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent).to receive(:call).once
        hybrid_intent.call
      end
    end
  end

  it 'calls the public handler when scope is GROUP' do
    allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::PublicHandler).to receive(:call).and_return('public success')
    @agent.make_current
    hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent.new(params: payload(hybrid_intent_params, scope: 'GROUP'))
    expect(hybrid_intent_handler.call).to eq('public success')
  end

  it 'calls the private v2 handler when scope is GROUP and private articles are present' do
    allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
    allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V2PrivateHandler).to receive(:call).and_return('private success')
    @agent.make_current
    hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent.new(params: payload(hybrid_intent_params(visibility: :agents), scope: 'GROUP'))
    expect(hybrid_intent_handler.call).to eq('private success')
  end

  it 'calls the private v1 handler when scope is GROUP and private articles are present' do
    allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V1PrivateHandler).to receive(:call).and_return('private success')
    @agent.make_current
    hybrid_intent_handler = ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent.new(params: payload(hybrid_intent_params(visibility: :agents), scope: 'GROUP'))
    expect(hybrid_intent_handler.call).to eq('private success')
  end
end
