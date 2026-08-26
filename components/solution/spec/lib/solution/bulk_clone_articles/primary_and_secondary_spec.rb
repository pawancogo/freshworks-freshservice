# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../helpers/solution/articles_test_helper_methods'

RSpec.describe Solution::BulkCloneArticles::PrimaryAndSecondary, type: :unit do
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
    context 'when cloning primary articles only (include_translated false)' do
      it 'clones each article via Solution::Article::Clone' do
        clone_double = instance_double(Solution::Article::Clone, call: get_permanent_article)
        allow(Solution::Article::Clone).to receive(:new).and_return(clone_double)
        allow(Rails.logger).to receive(:error)

        service = described_class.new(
          article_ids: [article1.id, article2.id],
          destination_folder_id: destination_folder.id,
          include_translated: false
        )
        service.call

        expect(Solution::Article::Clone).to have_received(:new).twice
        expect(clone_double).to have_received(:call).twice
      end

      it 'does not call CloneChildren when include_translated is false' do
        allow(Solution::Article::Clone).to receive(:new).and_return(instance_double(Solution::Article::Clone, call: get_permanent_article))
        allow(Rails.logger).to receive(:error)
        expect(Solution::Article::CloneChildren).not_to receive(:new)

        described_class.new(
          article_ids: [article1.id],
          destination_folder_id: destination_folder.id,
          include_translated: false
        ).call
      end
    end

    context 'when include_translated is true and parent has children' do
      before do
        account.account_additional_settings[:supported_languages] = %w[fr es]
        account.account_additional_settings.save
      end

      after do
        account.account_additional_settings[:supported_languages] = nil
        account.account_additional_settings.save
      end

      it 'calls CloneChildren for each cloned parent that has children' do
        parent_article = get_permanent_article
        parent_article.save!
        Solution::Article.create!(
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
        cloned_article = get_permanent_article
        clone_double = instance_double(Solution::Article::Clone, call: cloned_article)
        allow(Solution::Article::Clone).to receive(:new).and_return(clone_double)

        clone_children_double = instance_double(Solution::Article::CloneChildren, call: nil)
        expect(Solution::Article::CloneChildren).to receive(:new).with(
          parent_article_id: parent_article.id,
          cloned_parent_article_id: cloned_article.id
        ).and_return(clone_children_double)
        expect(clone_children_double).to receive(:call)

        described_class.new(
          article_ids: [parent_article.id],
          destination_folder_id: destination_folder.id,
          include_translated: true
        ).call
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

      it 'clones the parent article' do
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
        clone_double = instance_double(Solution::Article::Clone, call: get_permanent_article)

        expect(Solution::Article::Clone).to receive(:new) do |args|
          expect(args[:article].id).to eq(parent_article.id)
          expect(args[:destination_folder_id]).to eq(destination_folder.id)
          clone_double
        end

        described_class.new(
          article_ids: [child_article.id],
          destination_folder_id: destination_folder.id,
          include_translated: false
        ).call
      end
    end

    context 'when clone fails' do
      it 'logs error and does not call CloneChildren' do
        allow(Solution::Article::Clone).to receive(:new).and_return(instance_double(Solution::Article::Clone, call: nil))
        expect(Rails.logger).to receive(:error).with(/Failed to clone article/)
        expect(Solution::Article::CloneChildren).not_to receive(:new)

        described_class.new(
          article_ids: [article1.id],
          destination_folder_id: destination_folder.id,
          include_translated: true
        ).call
      end
    end

    context 'when article_ids is empty' do
      it 'does not call Clone or CloneChildren' do
        expect(Solution::Article::Clone).not_to receive(:new)
        expect(Solution::Article::CloneChildren).not_to receive(:new)

        described_class.new(
          article_ids: [],
          destination_folder_id: destination_folder.id,
          include_translated: true
        ).call
      end
    end

    context 'when args use string keys' do
      it 'accepts args with indifferent access' do
        allow(Solution::Article::Clone).to receive(:new).and_return(instance_double(Solution::Article::Clone, call: get_permanent_article))
        allow(Rails.logger).to receive(:error)

        expect do
          described_class.new(
            'article_ids' => [article1.id],
            'destination_folder_id' => destination_folder.id,
            'include_translated' => false
          ).call
        end.not_to raise_error
      end
    end
  end
end
