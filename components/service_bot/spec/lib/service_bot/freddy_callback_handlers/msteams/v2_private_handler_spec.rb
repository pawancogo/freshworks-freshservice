# frozen_string_literal: true

require 'spec_helper'
require_relative '../solution_articles_params_helpers'
require_relative 'hybrid_intent_payload_helper'
require_relative '../service_items_params_helpers'
require_relative '../hybrid_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V2PrivateHandler do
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

  context 'when mixed service item and solution article present' do
    it 'return the mixed response with articles shown equal to articles remaining and items shown is less than items remaining' do
      @agent.make_current
      stub_catalog_item_icon_url
      item = create_service_items(size: 5, visibility: :anyone)
      article = create_articles(size: 1, visibility: :anyone)
      hybrid = intent_meta_hybrid(articles: article, items: item)
      hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V2PrivateHandler.new(params: payload(hybrid), articles: article, items: item, hybrid_results: { solution_articles: article[0, 1], service_items: item[0, 2] })
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      template_values = hybrid_intent.send(:template_values)
      hybrid_intent.call
      expect(template_values[:solution_articles].size).to eq(1)
      expect(template_values[:service_items].size).to eq(2)
      expect(template_values[:feedback_controls][:more_solution_articles]).to be false
      expect(template_values[:feedback_controls][:more_service_items]).to be true
      expect(template_values[:feedback_controls][:search_on_portal]).to be true
      expect(template_values[:excluded_article_ids].size).to eq(1)
      expect(template_values[:excluded_item_ids].size).to eq(2)
    end

    it 'return the mixed response with articles shown equal to articles remaining and items shown equal to items remaining' do
      @agent.make_current
      stub_catalog_item_icon_url
      article = create_articles(size: 1, visibility: :anyone)
      item = create_service_items(size: 2, visibility: :anyone)
      hybrid = intent_meta_hybrid(articles: article, items: item)
      hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V2PrivateHandler.new(params: payload(hybrid), articles: article, items: item, hybrid_results: { solution_articles: article[0, 1], service_items: item[0, 2] })
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      template_values = hybrid_intent.send(:template_values)
      hybrid_intent.call
      expect(template_values[:solution_articles].size).to eq(1)
      expect(template_values[:service_items].size).to eq(2)
      expect(template_values[:feedback_controls][:more_solution_articles]).to be false
      expect(template_values[:feedback_controls][:more_service_items]).to be false
      expect(template_values[:feedback_controls][:search_on_portal]).to be true
      expect(template_values[:excluded_article_ids].size).to eq(1)
      expect(template_values[:excluded_item_ids].size).to eq(2)
    end

    it 'return the mixed response with articles shown less than articles remaining and items shown equal to items remaining' do
      @agent.make_current
      stub_catalog_item_icon_url
      article = create_articles(size: 4, visibility: :anyone)
      item = create_service_items(size: 2, visibility: :anyone)
      hybrid = intent_meta_hybrid(articles: article, items: item)
      hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V2PrivateHandler.new(params: payload(hybrid), articles: article, items: item, hybrid_results: { solution_articles: article[0, 1], service_items: item[0, 2] })
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      template_values = hybrid_intent.send(:template_values)
      hybrid_intent.call
      expect(template_values[:solution_articles].size).to eq(1)
      expect(template_values[:service_items].size).to eq(2)
      expect(template_values[:feedback_controls][:more_solution_articles]).to be true
      expect(template_values[:feedback_controls][:more_service_items]).to be false
      expect(template_values[:feedback_controls][:search_on_portal]).to be true
      expect(template_values[:excluded_article_ids].size).to eq(1)
      expect(template_values[:excluded_item_ids].size).to eq(2)
    end
  end

  context 'when dm scope is disabled' do
    it 'return the mixed response with articles shown equal to articles remaining and items shown is less than items remaining' do
      @agent.make_current
      stub_catalog_item_icon_url
      item = create_service_items(size: 5, visibility: :anyone)
      article = create_articles(size: 1, visibility: :anyone)
      hybrid = intent_meta_hybrid(articles: article, items: item)
      hybrid_intent = ServiceBot::FreddyCallbackHandlers::Msteams::Hybrid::V2PrivateHandler.new(params: payload(hybrid, scope: 'GROUP'), articles: article, items: item, hybrid_results: { solution_articles: article[0, 1], service_items: item[0, 2] })
      post_message_count = 0
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) { post_message_count += 1 }
      template_values = hybrid_intent.send(:template_values)
      hybrid_intent.call
      expect(post_message_count).to eq(2)
      expect(template_values[:solution_articles].size).to eq(1)
      expect(template_values[:service_items].size).to eq(2)
      expect(template_values[:feedback_controls][:more_solution_articles]).to be false
      expect(template_values[:feedback_controls][:more_service_items]).to be true
      expect(template_values[:feedback_controls][:search_on_portal]).to be true
      expect(template_values[:excluded_article_ids].size).to eq(1)
      expect(template_values[:excluded_item_ids].size).to eq(2)
    end
  end

  describe '#hybrid_suggestions_payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    let(:articles) do
      [
        { 'title' => 'Article 1', 'content' => 'Content 1' },
        { 'title' => 'Article 2', 'content' => 'Content 2' }
      ]
    end
    let(:items) { [] }
    let(:hybrid_results) { [] }

    subject(:handler) { described_class.new(params: params, articles: articles, items: items, hybrid_results: hybrid_results) }
    before do
      allow(handler).to receive(:template_values).and_return({ some_key: 'some_value' })
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:hybrid_suggestions_payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:hybrid_suggestions_payload)).to eq(:dm_payload_result)
      end
    end
  end
end
