# frozen_string_literal: true

require 'spec_helper'
require_relative '../../helpers/solution/articles_test_helper_methods'

RSpec.describe Solution::BulkCloneArticles, type: :unit do
  include SolutionsHelper
  include Solution::ArticlesTestHelperMethods

  let(:account) { Account.current }
  let(:agent) { add_test_agent(account) }
  let(:destination_folder) { get_folder }
  let(:article1) { get_permanent_article }
  let(:article2) { get_permanent_article }

  before do
    account.make_current
    agent.make_current
  end

  describe '#call' do
    context 'when enqueuing clone for privileged articles' do
      it 'enqueues BulkCloneArticlesWorker with correct args' do
        service = described_class.new(params: { ids: [article1.id, article2.id], destination_folder_id: destination_folder.id, include_translated: false })
        expect(SidekiqWorker).to receive(:enqueue).with(
          Solution::Article::BulkCloneArticlesWorker,
          hash_including(
            article_ids: match_array([article1.id, article2.id]),
            destination_folder_id: destination_folder.id,
            include_translated: false
          )
        )
        service.call
      end

      it 'returns success when all requested articles are privileged' do
        service = described_class.new(params: { ids: [article1.id, article2.id], destination_folder_id: destination_folder.id, include_translated: false })
        allow(SidekiqWorker).to receive(:enqueue)
        service.call
        expect(service.success?).to be true
      end
    end

    context 'when user lacks privilege for some articles' do
      it 'tracks unprivileged articles and enqueues only privileged ids' do
        service = described_class.new(params: { ids: [article1.id, 99999], destination_folder_id: destination_folder.id, include_translated: false })
        expect(SidekiqWorker).to receive(:enqueue).with(
          Solution::Article::BulkCloneArticlesWorker,
          hash_including(article_ids: match_array([article1.id]))
        )
        service.call
        summary = service.partial_response_summary
        expect(summary[:unprivileged_count]).to eq(1)
        expect(summary[:total_count]).to eq(2)
        expect(service.success?).to be false
      end
    end

    context 'when all requested ids are unprivileged' do
      it 'does not enqueue worker' do
        service = described_class.new(params: { ids: [99998, 99999], destination_folder_id: destination_folder.id, include_translated: false })
        expect(SidekiqWorker).not_to receive(:enqueue)
        service.call
        expect(service.success?).to be false
      end
    end

    context 'when include_translated is true' do
      it 'enqueues worker with include_translated' do
        parent_article = get_permanent_article
        service = described_class.new(params: { ids: [parent_article.id], destination_folder_id: destination_folder.id, include_translated: true })
        expect(SidekiqWorker).to receive(:enqueue).with(
          Solution::Article::BulkCloneArticlesWorker,
          hash_including(include_translated: true)
        )
        service.call
      end
    end

    context 'when params use solution_article nested format' do
      it 'extracts ids from nested params' do
        service = described_class.new(params: { solution_article: { ids: [article1.id, article2.id] }, destination_folder_id: destination_folder.id, include_translated: false })
        allow(SidekiqWorker).to receive(:enqueue)
        service.call
        summary = service.partial_response_summary
        expect(summary[:total_count]).to eq(2)
        expect(service.success?).to be true
      end
    end

    context 'when given child article id' do
      before do
        account.account_additional_settings[:supported_languages] = %w[fr es]
        account.account_additional_settings.save
      end

      after do
        account.account_additional_settings[:supported_languages] = nil
        account.account_additional_settings.save
      end

      it 'enqueues worker with child id (parent resolved in worker)' do
        parent_article = get_permanent_article
        parent_article.save!
        child_article = Solution::Article.create!(
          title: 'Child',
          description: '<p>Child</p>',
          folder_id: parent_article.folder_id,
          user_id: agent.id,
          account_id: account.id,
          workspace_id: parent_article.workspace_id,
          status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published],
          art_type: 2,
          parent_id: parent_article.id,
          language: 'es'
        )
        allow(SidekiqWorker).to receive(:enqueue).and_call_original
        service = described_class.new(params: { ids: [child_article.id], destination_folder_id: destination_folder.id, include_translated: false })
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          Solution::Article::BulkCloneArticlesWorker,
          hash_including(article_ids: match_array([child_article.id]))
        )
      end
    end
  end

  describe '#success?' do
    context 'when all requested articles are privileged' do
      it 'returns true' do
        service = described_class.new(params: { ids: [article1.id, article2.id], destination_folder_id: destination_folder.id, include_translated: false })
        allow(SidekiqWorker).to receive(:enqueue)
        service.call
        expect(service.success?).to be true
      end
    end

    context 'when user lacks privilege for some articles' do
      it 'returns false' do
        service = described_class.new(params: { ids: [article1.id, 99999], destination_folder_id: destination_folder.id, include_translated: false })
        allow(SidekiqWorker).to receive(:enqueue)
        service.call
        expect(service.success?).to be false
      end
    end

    context 'when some articles failed to clone (unprivileged)' do
      it 'returns false' do
        service = described_class.new(params: { ids: [article1.id, 99999], destination_folder_id: destination_folder.id, include_translated: false })
        allow(SidekiqWorker).to receive(:enqueue)
        service.call
        expect(service.success?).to be false
      end
    end
  end

  describe '#partial_response_summary' do
    it 'returns hash with success, total_count and unprivileged_count' do
      service = described_class.new(params: { ids: [article1.id, article2.id, 99999], destination_folder_id: destination_folder.id, include_translated: false })
      allow(SidekiqWorker).to receive(:enqueue)
      service.call
      summary = service.partial_response_summary
      expect(summary).to eq({
        success: "partial",
        total_count: 3,
        unprivileged_count: 1
      })
    end

    it 'returns hash with all counts (no success_count or failed_count)' do
      service = described_class.new(params: { ids: [article1.id, 99999], destination_folder_id: destination_folder.id, include_translated: false })
      allow(SidekiqWorker).to receive(:enqueue)
      service.call
      summary = service.partial_response_summary
      expect(summary.keys).to match_array(%i[success total_count unprivileged_count])
      expect(summary[:success]).to eq('partial')
      expect(summary[:total_count]).to eq(2)
      expect(summary[:unprivileged_count]).to eq(1)
    end
  end

  describe '#privileged_articles' do
    it 'uses all_visible_and_managing_folders scope to filter articles' do
      expect(Solution::Folder).to receive(:all_visible_and_managing_folders).with(account).and_call_original
      service = described_class.new(params: { ids: [article1.id], destination_folder_id: destination_folder.id, include_translated: false })
      service.send(:privileged_articles)
    end

    it 'returns only articles from accessible folders' do
      folder_scope_double = double('FolderScope')
      allow(Solution::Folder).to receive(:all_visible_and_managing_folders).and_return(folder_scope_double)
      allow(folder_scope_double).to receive(:pluck).with(:id).and_return([article1.folder_id])
      allow(folder_scope_double).to receive(:ids).and_return([article1.folder_id])
      service = described_class.new(params: { ids: [article1.id, article2.id], destination_folder_id: destination_folder.id, include_translated: false })
      service.send(:privileged_articles)
      expect(Solution::Folder).to have_received(:all_visible_and_managing_folders).with(account)
    end
  end
end
