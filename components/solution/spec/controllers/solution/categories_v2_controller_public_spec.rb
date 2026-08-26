# frozen_string_literal: true

require_relative '../../spec_helper'

module Solution
  RSpec.describe CategoriesV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(CategoriesCommonCases)
    include SolutionsHelper

    before do
      setup
      stub_public_api
      @user = add_test_agent(@account).make_current
    end

    after { @account.disable_msp }

    def request_params
      { version: 'v2', format: :json }
    end

    def new_category
      create_category(name: unique_solution_category_name('cat_v2_public'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
    end

    context 'Soft Delete Actions on public API' do
      before { @account.enable_er_solution_soft_delete! }
      after { @account.clear_er_solution_soft_delete! }

      describe 'GET #index with filter=trash' do
        it 'returns only soft-deleted categories', testId: '61803630' do
          category = new_category
          category.soft_delete!(@user)
          get(:index, controller_params(filter: 'trash'))
          assert_response(200)
          result = parse_response(response.body)
          category_ids = result['categories'].map { |c| c['id'] }
          expect(category_ids).to include(category.id)
        end

        it 'excludes non-deleted categories when filter=trash', testId: '61803631' do
          category = new_category
          get(:index, controller_params(filter: 'trash'))
          assert_response(200)
          result = parse_response(response.body)
          category_ids = result['categories'].map { |c| c['id'] }
          expect(category_ids).not_to include(category.id)
        end

        it 'returns non-deleted categories when filter is not trash', testId: '61803631' do
          category = new_category
          get(:index, controller_params({}))
          assert_response(200)
          result = parse_response(response.body)
          category_ids = result['categories'].map { |c| c['id'] }
          expect(category_ids).to include(category.id)
        end
      end

      describe 'DELETE #destroy' do
        it 'soft deletes a category and returns 204' do
          category = new_category
          delete(:destroy, construct_params(id: category.id))
          assert_response(204)
          expect(@account.solution_categories.find_by(id: category.id)).to be_nil
          expect(@account.solution_categories.only_deleted.find_by(id: category.id)).to be_present
        end

        it 'returns 404 for invalid category id', testId: '61803639' do
          delete(:destroy, construct_params(id: 0))
          assert_response(404)
        end
      end

      describe 'PUT #restore' do
        it 'restores a soft-deleted category with its folder and articles', testId: '61803619' do
          category = new_category
          folder = create_folder(name: Faker::Lorem.word, category_id: category.id)
          article = create_article(folder_id: folder.id, user_id: @user.id, status: 2, art_type: 2)
          category.soft_delete!(@user)
          folder.soft_delete!(@user)
          article.soft_delete!(@user)
          put(:restore, construct_params(id: category.id))
          assert_response(200)
          expect(@account.solution_categories.find_by(id: category.id)).to be_present
          expect(@account.folders.find_by(id: folder.id)).to be_present
          expect(@account.solution_articles.find_by(id: article.id)).to be_present
        end

        it 'returns 404 for a non-deleted category', testId: '61803620' do
          put(:restore, construct_params(id: new_category.id))
          assert_response(404)
        end
      end

      describe 'DELETE #permanent_delete' do
        it 'permanently deletes a soft-deleted category with its folders and articles', testId: '61803625' do
          category = new_category
          folder = create_folder(name: Faker::Lorem.word, category_id: category.id)
          article = create_article(folder_id: folder.id, user_id: @user.id, status: 2, art_type: 2)
          category.soft_delete!(@user)
          folder.soft_delete!(@user)
          article.soft_delete!(@user)
          delete(:permanent_delete, construct_params(id: category.id))
          assert_response(204)
          expect(@account.solution_categories.with_deleted.find_by(id: category.id)).to be_nil
          expect(@account.folders.with_deleted.find_by(id: folder.id)).to be_nil
          expect(@account.solution_articles.with_deleted.find_by(id: article.id)).to be_nil
        end

        it 'returns 404 for a non-deleted category', testId: '61803627' do
          delete(:permanent_delete, construct_params(id: new_category.id))
          assert_response(404)
        end
      end
    end
  end
end
