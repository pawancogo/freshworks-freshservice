# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../helpers/solution/articles_test_helper_methods'

RSpec.describe Solution::Article::CloneChildren, type: :unit do
  include SolutionsHelper
  include Solution::ArticlesTestHelperMethods

  before do
    @account = Account.current
    @agent = add_test_agent(@account)
    @agent.make_current
  end

  def create_child_article(parent_article, folder, language)
    Solution::Article.create!(
      title: "Child #{language}",
      description: '<p>Child content</p>',
      folder_id: folder.id,
      user_id: @agent.id,
      account_id: @account.id,
      workspace_id: folder.workspace_id,
      status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published],
      art_type: 2,
      parent_id: parent_article.id,
      language: language
    )
  end

  describe '#call with mocked articles' do
    let(:parent_article) { instance_double(Solution::Article, id: 1, folder_id: 10) }
    let(:cloned_parent_article) { instance_double(Solution::Article, id: 2, folder_id: 20) }
    let(:first_child_article) { instance_double(Solution::Article, id: 3) }
    let(:second_child_article) { instance_double(Solution::Article, id: 4) }
    let(:children) { [first_child_article, second_child_article] }
    let(:service) { described_class.new(parent_article_id: parent_article.id, cloned_parent_article_id: cloned_parent_article.id) }

    before do
      allow(Solution::Article).to receive(:find_by).with(id: parent_article.id).and_return(parent_article)
      allow(Solution::Article).to receive(:find_by).with(id: cloned_parent_article.id).and_return(cloned_parent_article)
      allow(parent_article).to receive(:children).and_return(children)
    end

    context 'when both parent articles exist' do
      it 'clones all children of the parent article' do
        first_cloner = instance_double(Solution::Article::Clone)
        second_cloner = instance_double(Solution::Article::Clone)
        expect(Solution::Article::Clone).to receive(:new).with(
          article: first_child_article,
          destination_folder_id: cloned_parent_article.folder_id,
          parent: cloned_parent_article
        ).and_return(first_cloner)
        expect(Solution::Article::Clone).to receive(:new).with(
          article: second_child_article,
          destination_folder_id: cloned_parent_article.folder_id,
          parent: cloned_parent_article
        ).and_return(second_cloner)
        expect(first_cloner).to receive(:call)
        expect(second_cloner).to receive(:call)
        service.call
      end
    end

    context 'when parent article does not exist' do
      it 'does not clone any children' do
        allow(Solution::Article).to receive(:find_by).with(id: parent_article.id).and_return(nil)
        expect(Solution::Article::Clone).not_to receive(:new)
        service.call
      end
    end

    context 'when cloned parent article does not exist' do
      it 'does not clone any children' do
        allow(Solution::Article).to receive(:find_by).with(id: cloned_parent_article.id).and_return(nil)
        expect(Solution::Article::Clone).not_to receive(:new)
        service.call
      end
    end

    context 'when parent has no children' do
      it 'does not call the cloner' do
        allow(parent_article).to receive(:children).and_return([])
        expect(Solution::Article::Clone).not_to receive(:new)
        service.call
      end
    end
  end

  describe '#call with real articles' do
    let(:source_folder) { get_folder }
    let(:destination_folder) { get_folder }

    before do
      # Enable multilingual support for child articles
      @account.account_additional_settings[:supported_languages] = %w[fr es]
      @account.account_additional_settings.save
    end

    after do
      # Clean up
      @account.account_additional_settings[:supported_languages] = nil
      @account.account_additional_settings.save
    end

    context 'when cloning children successfully' do
      it 'creates cloned children with the cloned parent' do
        # Create parent article
        parent_article = get_permanent_article
        parent_article.folder = source_folder
        parent_article.save!

        # Create child articles
        create_child_article(parent_article, source_folder, 'es')
        create_child_article(parent_article, source_folder, 'fr')

        # Create cloned parent
        cloned_parent = get_permanent_article
        cloned_parent.folder = destination_folder
        cloned_parent.save!

        # Clone children
        service = described_class.new(
          parent_article_id: parent_article.id,
          cloned_parent_article_id: cloned_parent.id
        )

        expect { service.call }.to change { Solution::Article.count }.by(2)

        # Verify children are cloned (reload to see new associations)
        cloned_parent.reload
        cloned_children = cloned_parent.children
        expect(cloned_children.count).to eq(2)
        expect(cloned_children.pluck(:language)).to match_array(%w[es fr])
        expect(cloned_children.pluck(:folder_id).uniq).to eq([destination_folder.id])
      end
    end

    context 'when parent article does not exist' do
      it 'does not create any articles' do
        cloned_parent = get_permanent_article
        cloned_parent.folder = destination_folder
        cloned_parent.save!

        service = described_class.new(
          parent_article_id: 99999,
          cloned_parent_article_id: cloned_parent.id
        )

        expect { service.call }.not_to change { Solution::Article.count }
      end
    end

    context 'when cloned parent article does not exist' do
      it 'does not create any articles' do
        parent_article = get_permanent_article
        parent_article.folder = source_folder
        parent_article.save!

        service = described_class.new(
          parent_article_id: parent_article.id,
          cloned_parent_article_id: 99999
        )

        expect { service.call }.not_to change { Solution::Article.count }
      end
    end

    context 'when parent has no children' do
      it 'does not create any articles' do
        parent_article = get_permanent_article
        parent_article.folder = source_folder
        parent_article.save!

        cloned_parent = get_permanent_article
        cloned_parent.folder = destination_folder
        cloned_parent.save!

        service = described_class.new(
          parent_article_id: parent_article.id,
          cloned_parent_article_id: cloned_parent.id
        )

        expect { service.call }.not_to change { Solution::Article.count }
      end
    end
  end
end
