# frozen_string_literal: true

require 'spec_helper'
require_relative '../solution_articles_params_helpers'
require_relative 'hybrid_intent_payload_helper'
require_relative '../service_items_params_helpers'
require_relative '../hybrid_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V1PrivateHandler do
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

  context 'when mixed service item and solution article present' do
    it 'returns the mixed response with articles shown is less than articles remaining and items shown is less than items remaining' do
      @agent.make_current
      item = create_service_items(size: 3, visibility: :anyone)
      article = create_articles( size: 3, visibility: :anyone)
      hybrid = intent_meta_hybrid(articles: article , items: item )
      hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V1PrivateHandler.new(params: payload(hybrid), articles:article, items:item , hybrid_results:{ solution_articles: article[0, 3], service_items: [] },)
      payload = hybrid_intent.send(:hybrid_suggestions_payload)
      expect_any_instance_of( ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      hybrid_intent.call
      resp_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(resp_values[:solution_articles].size).to eq(3)
      expect(resp_values[:service_items].size).to eq(0)
      expect(resp_values[:solution_articles].first.keys).to match_array(%i(id title description url external_article show_read_more))
      expect(resp_values[:feedback_controls][:more_service_items]).to be true
      expect(resp_values[:feedback_controls][:search_on_portal]).to be true
      expect(resp_values[:excluded_article_ids].size).to eq(3)
      expect(resp_values[:excluded_item_ids].size).to eq(0)
    end

    it 'return the mixed response with articles shown equal to articles remaining and items shown is less than items remaining' do
      @agent.make_current
      item = create_service_items(size: 5, visibility: :anyone)
      article = create_articles( size: 1, visibility: :anyone)
      hybrid = intent_meta_hybrid(articles: article , items: item )
      hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V1PrivateHandler.new(params: payload(hybrid), articles:article, items:item , hybrid_results:{ solution_articles: article[0, 1], service_items: item[0, 2] })
      expect_any_instance_of( ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      payload = hybrid_intent.send(:hybrid_suggestions_payload)
      hybrid_intent.call
      resp_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(resp_values[:solution_articles].first.keys).to match_array(%i(id title description url external_article show_read_more))
      expect(resp_values[:service_items].first.keys).to match_array([:name, :display_id, :currency_symbol, :cost, :short_description, :icon_url])
      expect(resp_values[:solution_articles].size).to eq(1)
      expect(resp_values[:service_items].size).to eq(2)
      expect(resp_values[:feedback_controls][:more_solution_articles]).to be false
      expect(resp_values[:feedback_controls][:more_service_items]).to be true
      expect(resp_values[:feedback_controls][:search_on_portal]).to be true
      expect(resp_values[:excluded_article_ids].size).to eq(1)
      expect(resp_values[:excluded_item_ids].size).to eq(2)
    end

    it 'return the mixed response with articles shown equal to articles remaining and items shown equal to items remaining' do
      @agent.make_current
      article = create_articles( size: 1, visibility: :anyone)
      item = create_service_items(size: 2, visibility: :anyone)
      hybrid = intent_meta_hybrid(articles: article , items: item )
      hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V1PrivateHandler.new(params: payload(hybrid), articles:article, items:item , hybrid_results:{ solution_articles: article[0, 1], service_items: item[0, 2] })
      payload = hybrid_intent.send(:hybrid_suggestions_payload)
      expect_any_instance_of( ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      hybrid_intent.call
      resp_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(resp_values[:solution_articles].first.keys).to match_array(%i(id title description url external_article show_read_more))
      expect(resp_values[:service_items].first.keys).to match_array([:name, :display_id, :currency_symbol, :cost, :short_description, :icon_url])
      expect(resp_values[:solution_articles].size).to eq(1)
      expect(resp_values[:service_items].size).to eq(2)
      expect(resp_values[:feedback_controls][:more_solution_articles]).to be false
      expect(resp_values[:feedback_controls][:more_service_items]).to be false
      expect(resp_values[:feedback_controls][:search_on_portal]).to be true
      expect(resp_values[:excluded_article_ids].size).to eq(1)
      expect(resp_values[:excluded_item_ids].size).to eq(2)
    end

    it 'return the mixed response with articles shown less than articles remaining and items shown equal to items remaining' do
      @agent.make_current
      article = create_articles( size: 4, visibility: :anyone)
      item = create_service_items(size: 2, visibility: :anyone)
      hybrid = intent_meta_hybrid(articles: article , items: item )
      hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V1PrivateHandler.new(params: payload(hybrid), articles:article, items:item , hybrid_results:{ solution_articles: article[0, 1], service_items: item[0, 2] })
      payload = hybrid_intent.send(:hybrid_suggestions_payload)
      expect_any_instance_of( ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      hybrid_intent.call
      resp_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(resp_values[:solution_articles].first.keys).to match_array(%i(id title description url external_article show_read_more))
      expect(resp_values[:service_items].first.keys).to match_array([:name, :display_id, :currency_symbol, :cost, :short_description, :icon_url])
      expect(resp_values[:solution_articles].size).to eq(1)
      expect(resp_values[:service_items].size).to eq(2)
      expect(resp_values[:feedback_controls][:more_solution_articles]).to be true
      expect(resp_values[:feedback_controls][:more_service_items]).to be false
      expect(resp_values[:feedback_controls][:search_on_portal]).to be true
      expect(resp_values[:excluded_article_ids].size).to eq(1)
      expect(resp_values[:excluded_item_ids].size).to eq(2)
    end
  end

  context 'when locale is set to de' do
    it 'translates the static keys in german language' do
      add_new_user(@account).make_current
      I18n.locale = "de"
      article = create_articles( size: 4, visibility: :anyone)
      item = create_service_items(size: 2, visibility: :anyone)
      hybrid = intent_meta_hybrid(articles: article , items: item )
      hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V1PrivateHandler.new(params: payload(hybrid), articles:article, items:item , hybrid_results:{ solution_articles: article[0, 1], service_items: item[0, 2] })
      payload = hybrid_intent.send(:hybrid_suggestions_payload)
      expect_any_instance_of( ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      hybrid_intent.call
      resp_values = payload.dig(:override, :MS_TEAMS, :values)
      [:account_domain, :solution_articles, :service_items, :feedback_meta, :feedback_controls, :excluded_item_ids, :excluded_article_ids, :service_items_count, :solution_articles_count].each { |k| resp_values.delete(k) }
      expect(resp_values).to eq(german_translation_values)
    ensure
      I18n.locale = I18n.default_locale
    end
  end
end
