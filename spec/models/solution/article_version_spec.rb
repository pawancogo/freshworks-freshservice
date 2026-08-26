# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe Solution::ArticleVersion, type: :model do
  include SolutionsHelper

  before_all do
    @account.make_current
    @user = create_dummy_customer
    @agent.make_current
    @article = @account.solution_articles.last
  end

  describe 'associations' do
    it { should belong_to(:account) }
    it { should belong_to(:created_by).class_name('User').optional }
    it { should belong_to(:updated_by).class_name('User').optional }
    it { should belong_to(:article).class_name('Solution::Article') }
  end

  describe '#article association' do
    # When er_solution_soft_delete is enabled, the belongs_to :article uses a scope (e.g. with_deleted).
    # Rails caches the loaded association, so multiple calls to version.article must return the same
    # instance. This is critical for restore: we set article.attachment_params then article.update(...);
    # if article were a new instance each time, attachment_params would be lost and attachments
    # would not be restored.
    context 'when er_solution_soft_delete is enabled' do
      before { @account.enable_er_solution_soft_delete! }
      after { @account.clear_er_solution_soft_delete! }

      it 'returns the same article instance on multiple calls (required for version restore)' do
        version = @article.current_version
        expect(version).to be_present, 'article should have a current version'

        first_call = version.article
        second_call = version.article

        expect(first_call).to equal(second_call)
      end
    end
  end

  describe 'validations' do
    it { should validate_presence_of(:article_id) }
    it { should validate_presence_of(:account_id) }
  end

  describe '#name' do
    it 'returns the name from additional_data' do
      article_version = Solution::ArticleVersion.new(additional_data: { 'name' => 'V.1' })
      expect(article_version.name).to eq('V.1')
    end
  end

  describe '#status' do
    it 'returns the correct status name' do
      article_version = Solution::ArticleVersion.new(status: 1)

      expect(article_version.status).to eq('draft')
    end
  end

  describe '#created_by' do
    it 'returns user info for created_by' do
      article_version = Solution::ArticleVersion.new(created_by: @user)

      expect(article_version.created_by.name).to eq(@user.name)
      expect(article_version.created_by.active).to eq(@user.active)
    end

    it 'returns empty updated by when not present' do
      article_version = Solution::ArticleVersion.new(created_by: @user)

      expect(article_version.updated_by).to be_nil
    end
  end

  describe '#updated_by' do
    it 'returns user info for updated_by' do
      article_version = Solution::ArticleVersion.new(updated_by: @user)

      expect(article_version.updated_by.name).to eq(@user.name)
      expect(article_version.updated_by.active).to eq(@user.active)
    end
  end

  describe '#restored_data' do
    it 'returns restored version data if version_restored_id exists' do
      article_version = create_article_version({ article: @article, agent: @agent, status: 2, additional_data: {} })
      restored_version = create_article_version({ article: @article, agent: @agent, status: 2, additional_data: {} })

      article_version.update(additional_data: article_version.additional_data.deep_merge({version_restored_id: restored_version.id}))
      expect(article_version.restored_from). to eq(restored_version)
    end

    it 'returns nil if version_restored_id does not exist' do
      article_version = create_article_version({ article: @article, agent: @agent, status: 2, additional_data: {} })
      expect(article_version.restored_from).to be_nil
    end
  end

  describe '#attachments' do
    it 'returns empty attachments when current article dont have any attachment' do
      article_version = create_article_version({ article: @article, additional_data: { attachments: [1] } })

      expect(article_version.attachments).to eq([])
    end
  end

  describe '#cloud_attachments' do
    it 'returns empty cloud files when current article dont have any attachment' do
      article_version = create_article_version({ article: @article, additional_data: { cloud_attachments: [1] } })

      expect(article_version.cloud_attachments).to eq([])
    end
  end

  describe 'article version_id update' do
    it 'updates the article with the correct version_id when version is saved' do
      article_version = create_article_version({ article: @article, agent: @agent, status: 2, additional_data: { name: 'V.1' } })
      @article.update_version_id(article_version)
      expect(@article.reload.version_id).to eq(article_version.id)
    end
  end
end
