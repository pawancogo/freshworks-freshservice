# frozen_string_literal: true

require_relative '../../spec_helper'

module Solution
  RSpec.describe ArticlesV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(ArticlesCommonCases)
    include(ArticlesTestHelperMethods)
    include SolutionsHelper

    before do
      setup
      stub_public_api
      @user = add_test_agent(@account).make_current
    end

    context 'Soft Delete Actions on public API' do
      before { @account.enable_er_solution_soft_delete! }
      after { @account.clear_er_solution_soft_delete! }

      describe 'GET #index with filter=trash' do
        it 'returns only soft-deleted articles for a given folder', testId: '61803628' do
          article = get_permanent_article
          folder = article.folder
          article.soft_delete!(@user)
          get(:index, controller_params(folder_id: folder.id, filter: 'trash'))
          assert_response(200)
          result = parse_response(response.body)
          article_ids = result['articles'].map { |a| a['id'] }
          expect(article_ids).to include(article.id)
        end

        it 'excludes non-deleted articles when filter=trash', testId: '61803631' do
          article = get_permanent_article
          folder = article.folder
          get(:index, controller_params(folder_id: folder.id, filter: 'trash'))
          assert_response(200)
          result = parse_response(response.body)
          article_ids = result['articles'].map { |a| a['id'] }
          expect(article_ids).not_to include(article.id)
        end

        it 'returns non-deleted articles when filter is not trash', testId: '61803631' do
          article = get_permanent_article
          folder = article.folder
          get(:index, controller_params(folder_id: folder.id))
          assert_response(200)
          result = parse_response(response.body)
          article_ids = result['articles'].map { |a| a['id'] }
          expect(article_ids).to include(article.id)
        end

        it 'returns articles from a soft-deleted folder when filter=trash' do
          article = get_permanent_article
          folder = article.folder
          article.soft_delete!(@user)
          folder.soft_delete!(@user)
          get(:index, controller_params(folder_id: folder.id, filter: 'trash'))
          assert_response(200)
          result = parse_response(response.body)
          article_ids = result['articles'].map { |a| a['id'] }
          expect(article_ids).to include(article.id)
        end
      end

      describe 'DELETE #destroy' do
        it 'soft deletes an article and returns 204', testId: '61803638' do
          article = get_permanent_article
          delete(:destroy, construct_params(id: article.id))
          assert_response(204)
          expect(@account.solution_articles.find_by(id: article.id)).to be_nil
          expect(@account.solution_articles.only_deleted.find_by(id: article.id)).to be_present
        end

        it 'returns 404 for invalid article id', testId: '61803639' do
          delete(:destroy, construct_params(id: 0))
          assert_response(404)
        end
      end

      describe 'PUT #restore' do
        it 'restores a soft-deleted article' do
          article = get_permanent_article
          article.soft_delete!(@user)
          put(:restore, construct_params(id: article.id))
          assert_response(200)
          expect(@account.solution_articles.find_by(id: article.id)).to be_present
        end

        it 'returns 404 for a non-deleted article', testId: '61803620' do
          article = get_permanent_article
          put(:restore, construct_params(id: article.id))
          assert_response(404)
        end
      end

      describe 'DELETE #permanent_delete' do
        it 'permanently deletes a soft-deleted article', testId: '61803623' do
          article = get_permanent_article
          article.soft_delete!(@user)
          delete(:permanent_delete, construct_params(id: article.id))
          assert_response(204)
          expect(@account.solution_articles.with_deleted.find_by(id: article.id)).to be_nil
        end

        it 'returns 404 for a non-deleted article', testId: '61803627' do
          article = get_permanent_article
          delete(:permanent_delete, construct_params(id: article.id))
          assert_response(404)
        end
      end
    end
  end
end
