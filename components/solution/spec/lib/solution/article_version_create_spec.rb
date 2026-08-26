# frozen_string_literal: true

RSpec.describe Solution::ArticleVersionCreate do
  include SolutionsHelper
  before do
    @account = Account.current
    @user = Account.current.agents.first.user.make_current
  end

  describe '#call' do
    context 'when article has the current version' do
      context 'when attachment is modified' do
        it 'create a new version' do
          article = create_article({ title: 'Test Article', description: 'Test description', user_id: @user.id, folder_id: @account.folders.last.id } )
          article.attachment_params = { private_attachments: {
            attachments: [1]
          }}
          article_version = Solution::ArticleVersionCreate.new(article: article).call
          expect(article_version.additional_data[:attachments]).to match_array([1])
        end
      end

      context 'when attachment is not modified' do
        it 'does not create a new version' do
          article = create_article({ title: 'Test Article', description: 'Test description', user_id: @user.id, folder_id: @account.folders.last.id } )
          article.attachment_params = { private_attachments: {
            attachments: article.current_version.attachment_ids || []
          }}
          article_version = Solution::ArticleVersionCreate.new(article: article).call
          expect(article_version).not_to be_present
        end
      end
    end

    context 'when article does not have the current version' do
      context 'when attachment is modified' do
        it 'create a new version' do
          article_without_version = create_article({ title: 'Test Article', description: 'Test description', user_id: @user.id, folder_id: @account.folders.last.id } )
          allow_any_instance_of(Solution::Article).to receive(:saved_changes).and_return({})
          article_without_version.attachment_params = { private_attachments: {
            attachments: [1]
          }}
          article_version = Solution::ArticleVersionCreate.new(article: article_without_version).call
          expect(article_version.additional_data[:attachments]).to match_array([1])
        end
      end

      context 'when attachment is not modified' do
        it 'does not create a new version' do
          article_without_version = create_article({ title: 'Test Article', description: 'Test description', user_id: @user.id, folder_id: @account.folders.last.id } )
          allow_any_instance_of(Solution::Article).to receive(:saved_changes).and_return({})
          article_without_version.attachment_params = { private_attachments: {
            attachments: article_without_version.attachments.map(&:id)
          }}
          article_version = Solution::ArticleVersionCreate.new(article: article_without_version).call
          expect(article_version).not_to be_present
        end
      end
    end
  end
end
