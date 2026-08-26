# frozen_string_literal: true

require_relative '../../spec_helper'

module Solution
  RSpec.describe FoldersV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(FoldersCommonCases)
    include SolutionsHelper
    include WorkspaceHelper
    include WorkspacesHelper
    include ClientHelper
    include ControllerTestHelper

    before do
      setup
      stub_public_api
      @user = add_test_agent(@account).make_current
    end

    def request_params
      { version: 'v2', format: :json }
    end

    def setup_category_and_folders
      @category1 = create_category(name: "category #{Time.now.to_i}#{rand(10**8)}", description: 'desc', is_default: false)
      @folder1 = test_folder(category: @category1, visibility: :logged_users)
      @folder2 = test_folder(category: @category1, visibility: :logged_users, parent_id: @folder1.id)
      @folder3 = test_folder(category: @category1, visibility: :logged_users, parent_id: @folder1.id)
    end

    def test_folder(category:, visibility: :anyone, parent_id: nil)
      create_folder(name: "folder #{Time.now.to_i}#{rand(10**8)}",
                    description: 'desc', category_id: category.id,
                    visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[visibility], parent_id: parent_id)
    end

    context 'Soft Delete Actions on public API' do
      before do
        @account.enable_er_solution_soft_delete!
        setup_category_and_folders
      end

      after { @account.clear_er_solution_soft_delete! }

      describe 'GET #index with filter=trash' do
        it 'returns only soft-deleted folders for a category', testId: '61803629' do
          @folder2.soft_delete!(@user)
          get(:index, controller_params(category_id: @category1.id, filter: 'trash'))
          assert_response(200)
        end

        it 'excludes non-deleted folders when filter=trash', testId: '61803631' do
          get(:index, controller_params(category_id: @category1.id, filter: 'trash'))
          assert_response(200)
          result = parse_response(response.body)
          folder_ids = result['folders'].map { |f| f['id'] }
          expect(folder_ids).not_to include(@folder1.id)
        end

        it 'returns non-deleted folders when filter is not trash', testId: '61803631' do
          get(:index, controller_params(category_id: @category1.id))
          assert_response(200)
          result = parse_response(response.body)
          folder_ids = result['folders'].map { |f| f['id'] }
          expect(folder_ids).to include(@folder1.id)
        end
      end

      describe 'DELETE #destroy' do
        it 'soft deletes a folder and returns 204' do
          delete(:destroy, construct_params(id: @folder1.id))
          assert_response(204)
          expect(@account.folders.find_by(id: @folder1.id)).to be_nil
          expect(@account.folders.only_deleted.find_by(id: @folder1.id)).to be_present
        end

        it 'returns 404 for invalid folder id', testId: '61803639' do
          delete(:destroy, construct_params(id: 0))
          assert_response(404)
        end
      end

      describe 'PUT #restore' do
        it 'restores a soft-deleted folder and its articles', testId: '61803618' do
          article = create_article(folder_id: @folder1.id, user_id: @user.id, status: 2, art_type: 2)
          @folder1.soft_delete!(@user)
          article.soft_delete!(@user)
          put(:restore, construct_params(id: @folder1.id))
          assert_response(200)
          expect(@account.folders.find_by(id: @folder1.id)).to be_present
          expect(@account.solution_articles.find_by(id: article.id)).to be_present
        end

        it 'returns 404 for a non-deleted folder', testId: '61803620' do
          put(:restore, construct_params(id: @folder1.id))
          assert_response(404)
        end
      end

      describe 'DELETE #permanent_delete' do
        it 'permanently deletes a soft-deleted folder and its articles', testId: '61803624' do
          article = create_article(folder_id: @folder1.id, user_id: @user.id, status: 2, art_type: 2)
          @folder1.soft_delete!(@user)
          article.soft_delete!(@user)
          delete(:permanent_delete, construct_params(id: @folder1.id))
          assert_response(204)
          expect(@account.folders.with_deleted.find_by(id: @folder1.id)).to be_nil
          expect(@account.solution_articles.with_deleted.find_by(id: article.id)).to be_nil
        end

        it 'returns 404 for a non-deleted folder', testId: '61803627' do
          delete(:permanent_delete, construct_params(id: @folder1.id))
          assert_response(404)
        end
      end
    end
  end
end
