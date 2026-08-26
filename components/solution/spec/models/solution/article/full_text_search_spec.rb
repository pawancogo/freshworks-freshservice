# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../helpers/solution/articles_test_helper_methods'

RSpec.describe Solution::Article::FullTextSearch, type: :model do
  include Solution::ArticlesTestHelperMethods

  let(:account) { Account.current }
  let(:agent) { add_test_agent(account) }
  let(:handler_double) { instance_double(Search::V2::QueryHandler, query_results: query_results, total_entries: 2) }
  let(:article_one) { instance_double(Solution::Article, id: 101, folder_id: 10, status: 2) }
  let(:article_two) { instance_double(Solution::Article, id: 102, folder_id: 99, status: 2) }
  let(:query_results) { [article_one, article_two] }

  before do
    account.make_current
    agent.make_current
    allow(Search::V2::QueryHandler).to receive(:new).and_return(handler_double)
    allow(Search::Fql::FolderQuery).to receive(:new).and_return(
      instance_double(Search::Fql::FolderQuery, build_freshquery: '(folder_fql)')
    )
    allow(Solution::Language).to receive(:freshquery).and_return('lang:en')
    stub_folder_accessible_ids([10, 20])
  end

  def stub_folder_accessible_ids(ids)
    folders_double = double('FoldersAssoc')
    relation_double = double('FolderRelation')
    allow(account).to receive(:folders).and_return(folders_double)
    allow(folders_double).to receive(:all_visible_and_managing_folders).with(account).and_return(relation_double)
    allow(relation_double).to receive(:where).and_return(relation_double)
    allow(relation_double).to receive(:ids).and_return(ids)
  end

  def stub_managing_folder_ids(ids)
    scope = double('ManagingScope')
    allow(Solution::Folder).to receive(:all_managing_folders).with(account).and_return(scope)
    allow(scope).to receive(:ids).and_return(ids)
  end

  describe '#call' do
    it 'returns query_results from Search::V2::QueryHandler' do
      service = described_class.new(params: {})
      expect(service.call).to eq(query_results)
    end

    it 'memoizes searched_articles so QueryHandler is constructed once' do
      service = described_class.new(params: {})
      service.call
      service.call
      expect(Search::V2::QueryHandler).to have_received(:new).once
    end
  end

  describe 'Search::V2::QueryHandler integration' do
    it 'passes account, context, pagination, and article es_models' do
      described_class.new(params: { page: 2, per_page: 10 }).call
      expect(Search::V2::QueryHandler).to have_received(:new).with(
        hash_including(
          account_id: account.id,
          context: described_class::SEARCH_CONTEXT,
          current_page: 2,
          offset: 10,
          types: ['article'],
          es_models: {
            'article' => {
              model: 'Solution::Article',
              associations: Solution::Article::ARTICLE_INCLUDES
            }
          }
        )
      )
    end

    it 'builds es_params with search_term, offsets, and freshquery from filters' do
      frozen_time = Time.zone.local(2026, 4, 22, 0, 0, 0)
      allow(Time.zone).to receive(:now).and_return(frozen_time)
      now_iso = frozen_time.utc.iso8601
      described_class.new(
        params: {
          search_term: "O'Brien",
          status: 2,
          category_id: 7,
          review_status: 'within',
          language: 'en'
        }
      ).call

      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        es = args[:es_params]
        expect(es[:search_term]).to eq("O'Brien")
        expect(es[:size]).to eq(ApiSearchConstants::MAX_ITEMS_PER_PAGE)
        expect(es[:offset]).to eq(0)
        expect(es[:from]).to eq(0)
        expect(es[:account_id]).to eq(account.id)
        expect(es).not_to have_key(:solution_article_ids)
        fq = es[:freshquery]
        expect(fq).to include("~title,desc_un_html,tag_names:'O\\'Brien'")
        expect(fq).to include('(folder_fql)')
        expect(fq).to include('( folder_category_id:7 )')
        expect(fq).to include('status:2')
        expect(fq).to include("review_date:>'#{now_iso}'")
        expect(fq).to include('lang:en')
      end
    end

    it 'includes comma-separated status as a single freshquery clause' do
      described_class.new(params: { status: '1,2', page: 1 }).call
      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        expect(args[:es_params][:freshquery]).to include('status:1,2')
        expect(args[:es_params]).not_to have_key(:solution_article_ids)
      end
    end

    it 'includes status in freshquery for status-only filter' do
      described_class.new(params: { status: '5', page: 1 }).call
      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        expect(args[:es_params][:freshquery]).to include('status:5')
        expect(args[:es_params]).not_to have_key(:solution_article_ids)
      end
    end
  end

  describe '#meta' do
    it 'returns count, page, per_page, and managed_by for full publish/delete access' do
      agent_record = agent.agent
      allow(agent_record).to receive(:all_solutions_permission).with(:publish_solution).and_return(true)
      allow(agent_record).to receive(:all_solutions_permission).with(:delete_solution).and_return(false)

      meta = described_class.new(params: { page: 1 }).meta
      expect(meta[:count]).to eq(2)
      expect(meta[:page]).to eq(1)
      expect(meta[:per_page]).to eq(ApiSearchConstants::MAX_ITEMS_PER_PAGE)
      expect(meta[:managed_by]).to contain_exactly(101, 102)
    end

    it 'returns managed_by limited to articles in managing folders when lacking global manage' do
      agent_record = agent.agent
      allow(agent_record).to receive(:all_solutions_permission).with(:publish_solution).and_return(false)
      allow(agent_record).to receive(:all_solutions_permission).with(:delete_solution).and_return(false)
      stub_managing_folder_ids([10])

      meta = described_class.new(params: {}).meta
      expect(meta[:managed_by]).to eq([101])
    end
  end

  describe 'pagination' do
    it 'defaults page to 1 when page is zero or negative' do
      described_class.new(params: { page: 0 }).call
      expect(Search::V2::QueryHandler).to have_received(:new).with(hash_including(current_page: 1, offset: 0))
    end

    it 'uses per_page from params when within ApiSearchConstants::MAX_ITEMS_PER_PAGE' do
      described_class.new(params: { per_page: 5, page: 3 }).call
      expect(Search::V2::QueryHandler).to have_received(:new).with(hash_including(offset: 10))
      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        expect(args[:es_params][:size]).to eq(5)
      end
    end

    it 'falls back to max per_page when param is out of range' do
      described_class.new(params: { per_page: 9999 }).call
      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        expect(args[:es_params][:size]).to eq(ApiSearchConstants::MAX_ITEMS_PER_PAGE)
      end
    end
  end

  describe 'review_status filter' do
    it "uses review_date past comparison for 'past'" do
      frozen_time = Time.zone.local(2026, 1, 15, 0, 0, 0)
      allow(Time.zone).to receive(:now).and_return(frozen_time)
      now_iso = frozen_time.utc.iso8601
      described_class.new(params: { review_status: 'past' }).call
      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        expect(args[:es_params][:freshquery]).to include("review_date:<'#{now_iso}'")
      end
    end
  end

  describe 'outdated filter' do
    it 'includes outdated:true in freshquery when outdated is integer 1' do
      described_class.new(params: { outdated: 1 }).call
      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        expect(args[:es_params][:freshquery]).to include('outdated:true')
        expect(args[:es_params]).not_to have_key(:solution_article_ids)
      end
    end

    it 'combines outdated and status in freshquery' do
      described_class.new(params: { outdated: 1, status: '2' }).call
      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        fq = args[:es_params][:freshquery]
        expect(fq).to include('outdated:true')
        expect(fq).to include('status:2')
      end
    end
  end

  describe 'untranslated filter' do
    it 'uses primary language freshquery and does not pass solution_article_ids' do
      expect(Solution::Language).to receive(:freshquery).with(no_args).and_return('lang:primary')
      described_class.new(params: { filter: 'untranslated', language: 'fr' }).call
      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        expect(args[:es_params][:freshquery]).to include('lang:primary')
        expect(args[:es_params]).not_to have_key(:solution_article_ids)
      end
    end

    it 'combines untranslated with status in freshquery' do
      expect(Solution::Language).to receive(:freshquery).with(no_args).and_return('lang:primary')
      described_class.new(params: { filter: 'untranslated', language: 'fr', status: '1,2' }).call
      expect(Search::V2::QueryHandler).to have_received(:new) do |args|
        fq = args[:es_params][:freshquery]
        expect(fq).to include('lang:primary')
        expect(fq).to include('status:1,2')
      end
    end
  end
end
