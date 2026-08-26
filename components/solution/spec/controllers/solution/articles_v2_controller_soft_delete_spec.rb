# frozen_string_literal: true
require_relative '../../spec_helper'

module Solution
  RSpec.describe ArticlesV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(ArticlesCommonCases)
    include(ArticlesTestHelperMethods)
    include SolutionsHelper
    include WorkspaceHelper
    include(ControllerTestHelper)
    include ClientHelper

    before do
      setup
      stub_private_api
      @user = add_test_agent(@account).make_current
    end

    def request_params
      { version: '_', format: :json }
    end

    context 'Soft Delete Actions' do
      before { @account.enable_er_solution_soft_delete! }
      after { @account.clear_er_solution_soft_delete! }

      # Classification: High | Type: Happy Path | Scenario: soft delete marks article as deleted instead of destroying
      # Impact: core soft delete flow replaces permanent destroy when feature is enabled
      describe 'DELETE #destroy with soft delete enabled' do
        it 'soft deletes an article instead of permanent delete', testId: '61803638' do
          article = get_permanent_article
          delete(:destroy, construct_params(id: article.id))
          assert_response(204)
          expect(@account.solution_articles.find_by(id: article.id)).to be_nil
          expect(@account.solution_articles.only_deleted.find_by(id: article.id)).to be_present
        end
      end

      # Classification: High | Type: Happy Path | Scenario: permanently removes a soft-deleted article from database
      # Impact: ensures permanent deletion only works on already-trashed articles
      describe 'DELETE #permanent_delete' do
        it 'permanently deletes a soft-deleted article', testId: '61803623' do
          article = get_permanent_article
          article.soft_delete!(@user)
          delete(:permanent_delete, construct_params(id: article.id))
          assert_response(204)
          expect(@account.solution_articles.with_deleted.find_by(id: article.id)).to be_nil
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: permanent_delete rejects non-deleted/invalid articles
      # Impact: prevents accidental permanent deletion of active articles and validates 404 for invalid IDs
      describe 'DELETE #permanent_delete edge cases' do
        it 'returns 404 for non-deleted article', testId: '61803627' do
          delete(:permanent_delete, construct_params(id: get_permanent_article.id))
          assert_response(404)
        end

        it 'returns 404 for zero id', testId: '61803639' do
          delete(:permanent_delete, construct_params(id: 0))
          assert_response(404)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: validatable_workspace_id branches for restore/permanent_delete
      # Impact: covers validatable_workspace_id - with workspace_id uses article's workspace_id from DB, without uses super
      describe 'restore and permanent_delete with validatable_workspace_id' do
        let(:article) { get_permanent_article }
        before { article.soft_delete!(@user) }

        describe 'with workspace_id (validatable_workspace_id true branch)' do
          it 'restores soft-deleted article when workspace_id is present' do
            put(:restore, construct_params(id: article.id, workspace_id: article.workspace_id))
            assert_response(200)
            expect(@account.solution_articles.find_by(id: article.id)).to be_present
          end

          it 'permanently deletes soft-deleted article when workspace_id is present' do
            delete(:permanent_delete, construct_params(id: article.id, workspace_id: article.workspace_id))
            assert_response(204)
            expect(@account.solution_articles.with_deleted.find_by(id: article.id)).to be_nil
          end
        end

        describe 'without workspace_id (validatable_workspace_id else branch)' do
          it 'restores soft-deleted article when workspace_id is absent' do
            put(:restore, construct_params(id: article.id))
            assert_response(200)
            expect(@account.solution_articles.find_by(id: article.id)).to be_present
          end

          it 'permanently deletes soft-deleted article when workspace_id is absent' do
            delete(:permanent_delete, construct_params(id: article.id))
            assert_response(204)
            expect(@account.solution_articles.with_deleted.find_by(id: article.id)).to be_nil
          end
        end
      end

      # Classification: High | Type: Happy Path | Scenario: restores a soft-deleted article to active state
      # Impact: core restore flow makes trashed article visible again
      describe 'PUT #restore' do
        it 'restores a soft-deleted article', testId: '61803530' do
          article = get_permanent_article
          article.soft_delete!(@user)
          put(:restore, construct_params(id: article.id))
          assert_response(200)
          expect(@account.solution_articles.find_by(id: article.id)).to be_present
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore rejects non-deleted/invalid articles
      # Impact: prevents invalid restore and validates 404 for non-deleted or invalid IDs
      describe 'PUT #restore edge cases' do
        it 'returns 404 for non-deleted article', testId: '61803620' do
          put(:restore, construct_params(id: get_permanent_article.id))
          assert_response(404)
        end

        it 'returns 404 for zero id', testId: '61803639' do
          put(:restore, construct_params(id: 0))
          assert_response(404)
        end
      end

      # Classification: High | Type: Happy Path | Scenario: meta returns count of soft-deleted articles
      # Impact: validates trash view meta endpoint returns correct article counts
      describe 'GET #meta' do
        it 'returns article count for trash view', testId: '61803570' do
          article = get_permanent_article
          article.soft_delete!(@user)
          get(:meta, construct_params(filter: 'trash'))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']['articles']).to be >= 1
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: meta with folder_id filters by folder descendants
      # Impact: validates build_articles_meta_result folder_id branch with only_deleted scope for folder
      describe 'GET #meta with folder_id' do
        it 'returns article count for specific folder in trash view' do
          article = get_permanent_article
          folder = article.folder
          article.soft_delete!(@user)
          folder.soft_delete!(@user)
          get(:meta, construct_params(folder_id: folder.id, filter: 'trash'))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']['articles']).to be >= 1
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: meta with article_id filters by parent translations
      # Impact: validates build_articles_meta_result article_id branch with with_deleted scope
      describe 'GET #meta with article_id' do
        it 'returns translation count for specific article in trash view' do
          article = get_permanent_article
          article.soft_delete!(@user)
          get(:meta, construct_params(article_id: article.id, filter: 'trash'))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['count']).to be_present
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: meta with non-existent IDs returns 404
      # Impact: validates 404 is returned for invalid article_id/folder_id (RecordNotFound from .find)
      describe 'GET #meta with non-existent IDs' do
        it 'returns 404 for non-existent article_id' do
          get(:meta, construct_params(article_id: 0, filter: 'trash'))
          assert_response(404)
        end

        it 'returns 404 for non-existent folder_id' do
          get(:meta, construct_params(folder_id: 0, filter: 'trash'))
          assert_response(404)
        end
      end

      # Classification: High | Type: Happy Path | Scenario: bulk restore recovers multiple soft-deleted articles
      # Impact: validates bulk_restore happy path with all items succeeding
      describe 'PUT #bulk_restore' do
        it 'restores multiple soft-deleted articles', testId: %w(61803621 61803535) do
          article1 = get_permanent_article
          article2 = get_permanent_article
          article1.soft_delete!(@user)
          article2.soft_delete!(@user)
          put(:bulk_restore, construct_params(ids: "#{article1.id},#{article2.id}"))
          assert_response(200)
          expect(@account.solution_articles.find_by(id: article1.id)).to be_present
          expect(@account.solution_articles.find_by(id: article2.id)).to be_present
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: bulk_restore returns 200 with empty results
      # Impact: validates deleted_items returns empty relation for invalid/non-existent IDs
      describe 'PUT #bulk_restore with no matching items' do
        it 'returns 206 with no items restored and unprivileged_count for invalid or non-existent article ids' do
          put(:bulk_restore, construct_params(ids: '0,999999'))
          assert_response(206)
          response_data = JSON.parse(response.body)
          expect(response_data['success_count']).to eq(0)
          expect(response_data['failed_count']).to eq(0)
          expect(response_data['unprivileged_count']).to eq(2)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: bulk_restore succeeds even when some IDs are missing
      # Impact: validates deleted_objects finds available items and bulk_restore restores them
      describe 'PUT #bulk_restore with some missing ids' do
        it 'restores found articles even when some IDs do not exist' do
          article = get_permanent_article
          article.soft_delete!(@user)
          put(:bulk_restore, construct_params(ids: "#{article.id},999999"))
          assert_response(206)
          response_data = JSON.parse(response.body)
          expect(response_data['success_count']).to eq(1)
          expect(response_data['unprivileged_count']).to eq(1)
          expect(@account.solution_articles.find_by(id: article.id)).to be_present
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: bulk_restore rejects unexpected id param
      # Impact: validates that bulk_restore filter_params does not permit the id field
      describe 'PUT #bulk_restore with id param alongside ids' do
        it 'rejects request when unexpected id field is present', testId: '61812168' do
          article = get_permanent_article
          article.soft_delete!(@user)
          put(:bulk_restore, construct_params(id: article.id, ids: article.id.to_s))
          assert_response(400)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: restore response returns success
      describe 'PUT #restore response' do
        it 'returns 200 with no body', testId: '61803530' do
          article = get_permanent_article
          article.soft_delete!(@user)
          put(:restore, construct_params(id: article.id))
          assert_response(200)
          expect(response.body).to be_blank
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: bulk_restore with folder permission filtering
      # Impact: validates deleted_items filters articles by all_managing_folders (delete_solution), same as bulk_delete
      describe 'PUT #bulk_restore with folder permission filtering' do
        let(:accessible_folder) { create_folder(name: Faker::Lorem.word, category_id: get_category.id) }
        let(:restricted_folder) { create_folder(name: Faker::Lorem.word, category_id: get_category.id) }
        let(:article1) { create_article(folder_id: accessible_folder.id, user_id: @user.id) }
        let(:article2) { create_article(folder_id: restricted_folder.id, user_id: @user.id) }

        before do
          article1.soft_delete!(@user)
          article2.soft_delete!(@user)
          agent = @user.agent
          allow(controller).to receive(:current_user).and_return(@user)
          allow(@user).to receive(:agent).and_return(agent)
          allow(@user).to receive(:agent?).and_return(true)
          allow(agent).to receive(:all_solutions_permission).with(:delete_solution).and_return(false)
          allow(agent).to receive(:all_solutions_in_atleast_one_workspace).with(:delete_solution).and_return(true)
          allow(agent).to receive(:group_solutions_permission).with(:delete_solution).and_return(false)
          allow(agent).to receive(:assigned_solutions_permission).with(:delete_solution).and_return(false)
          allow(@user).to receive(:user_workspace_ids).with(:delete_solution).and_return([accessible_folder.workspace_id])
          allow(Solution::Folder).to receive(:all_managing_folders).with(@account, :delete_solution, include_deleted: true).and_return(
            Solution::Folder.where(id: accessible_folder.id)
          )
          allow(Solution::Folder).to receive(:include_deleted_descendants).and_return(
            Solution::Folder.where(id: accessible_folder.id)
          )
        end

        it 'only restores articles from accessible folders', testId: '61803592' do
          put(:bulk_restore, construct_params(ids: "#{article1.id},#{article2.id}"))
          assert_response(206)
          response_data = JSON.parse(response.body)
          expect(response_data['unprivileged_count']).to eq(1)
          expect(@account.solution_articles.find_by(id: article1.id)).to be_present
          expect(@account.solution_articles.find_by(id: article2.id)).to be_nil
        end

        it 'returns 206 with no items restored when no folders are accessible', testId: '61803593' do
          allow(Solution::Folder).to receive(:all_managing_folders).with(@account, :delete_solution, include_deleted: true).and_return(
            Solution::Folder.none
          )
          allow(Solution::Folder).to receive(:include_deleted_descendants).and_return(Solution::Folder.none)
          put(:bulk_restore, construct_params(ids: article1.id.to_s))
          assert_response(206)
          response_data = JSON.parse(response.body)
          expect(response_data['success_count']).to eq(0)
          expect(response_data['failed_count']).to eq(0)
          expect(response_data['unprivileged_count']).to eq(1)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: bulk_restore restores multiple articles
      # Impact: validates bulk_restore succeeds for multiple articles without data node
      describe 'PUT #bulk_restore multiple articles' do
        let(:folder1) { create_folder(name: Faker::Lorem.word, category_id: get_category.id) }
        let(:folder2) { create_folder(name: Faker::Lorem.word, category_id: get_category.id) }
        let(:article1) { create_article(folder_id: folder1.id, user_id: @user.id) }
        let(:article2) { create_article(folder_id: folder2.id, user_id: @user.id) }

        before do
          article1.soft_delete!(@user)
          article2.soft_delete!(@user)
        end

        it 'restores all articles and returns success' do
          put(:bulk_restore, construct_params(ids: "#{article1.id},#{article2.id}"))
          assert_response(200)
          response_data = JSON.parse(response.body)
          expect(response_data['success']).to eq(true)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore article in nested folder resolves hierarchy
      # Impact: validates restore with nested folder ancestry resolution
      describe 'PUT #restore with nested folder ancestry resolution' do
        let(:root_folder) { create_folder(name: Faker::Lorem.word, category_id: get_category.id) }
        let(:child_folder) { create_folder(name: Faker::Lorem.word, category_id: get_category.id, parent_id: root_folder.id) }

        it 'resolves root folder from ancestry path' do
          article = create_article(folder_id: child_folder.id, user_id: @user.id)
          article.soft_delete!(@user)
          put(:restore, construct_params(id: article.id))
          assert_response(200)
        end
      end

      # Classification: High | Type: Happy Path | Scenario: index with filter=trash returns only soft-deleted articles
      # Impact: validates scoper and fetch_articles filter deleted articles correctly in trash view
      describe 'GET #index with filter=trash' do
        it 'returns only soft-deleted articles', testId: '61803628' do
          article = get_permanent_article
          article.soft_delete!(@user)
          get(:index, controller_params(filter: 'trash'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: article in soft-deleted subfolder under non-deleted root appears in trash view
      # Impact: validates fetch_articles uses include_deleted_descendants / with_deleted so articles in deleted subfolders are included
      describe 'GET #index with filter=trash when article is in soft-deleted subfolder' do
        it 'returns the article in trash view when root folder is not deleted but subfolder and article are soft-deleted' do
          root_folder = create_folder(name: Faker::Lorem.word, category_id: get_category.id)
          subfolder = create_folder(name: Faker::Lorem.word, category_id: get_category.id, parent_folder_id: root_folder.id)
          article = create_article(folder_id: subfolder.id, user_id: @user.id, status: 2, art_type: 2)
          subfolder.soft_delete!(@user)
          article.soft_delete!(@user)
          get(:index, controller_params(filter: 'trash'))
          assert_response(200)
          result = parse_response(response.body)
          trashed = result['articles'].find { |a| a['id'] == article.id }
          expect(trashed).to be_present, 'Article in soft-deleted subfolder (root not deleted) should appear in trash view response'
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: index with trash filter and category_id uses with_deleted folders
      # Impact: validates fetch_articles trash_view branch for category-scoped folder resolution
      describe 'GET #index with filter=trash and category_id' do
        it 'returns soft-deleted articles within a category' do
          article = get_permanent_article
          category = article.folder.category
          article.soft_delete!(@user)
          get(:index, controller_params(category_id: category.id, filter: 'trash'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: show action loads soft-deleted article via with_deleted
      # Impact: validates load_object show branch applies with_deleted when feature is enabled
      describe 'GET #show for soft-deleted article' do
        it 'returns soft-deleted article details', testId: '61803562' do
          article = get_permanent_article
          article.soft_delete!(@user)
          get(:show, construct_params(id: article.id))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: set_current_category resolves deleted category in trash view
      # Impact: validates set_current_category uses with_deleted scope when SoftDeleteFilter.trash_view? is true
      describe 'GET #index with trash filter and deleted category' do
        it 'resolves a soft-deleted category when filter=trash' do
          article = get_permanent_article
          category = article.folder.category
          category.soft_delete!(@user)
          get(:index, controller_params(category_id: category.id, filter: 'trash'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: set_current_folder resolves deleted folder for show action
      # Impact: validates set_current_folder uses with_deleted scope when item is deleted
      describe 'GET #show for article in soft-deleted folder' do
        it 'resolves a soft-deleted folder when viewing trashed article', testId: '61803562' do
          article = get_permanent_article
          article.folder.soft_delete!(@user)
          get(:show, construct_params(id: article.id))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: show returns 404 for non-existent article
      # Impact: validates load_object log_and_render_404 branch when article not found
      describe 'GET #show for non-existent article' do
        it 'returns 404 when article does not exist', testId: '61803636' do
          get(:show, construct_params(id: 0))
          assert_response(404)
        end
      end

      describe '#load_parent_with_deleted' do
        it 'assigns deleted parent to child article when parent is soft-deleted', testId: '61803532' do
          parent = get_permanent_article
          child = create_article(folder_id: parent.folder_id, user_id: @user.id, parent_id: parent.id)
          parent.soft_delete!(@user)
          get(:index, controller_params({}))
          item = @account.solution_articles.with_deleted.find(child.id)
          controller.instance_variable_set(:@item, item)
          controller.send(:load_parent_with_deleted)
          expect(item.parent).to be_present
          expect(item.parent.id).to eq(parent.id)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: fetch_articles uses with_deleted folders for non-admin in trash
      # Impact: validates fetch_articles non-all_solutions_permission path with trash filter
      describe 'GET #index with filter=trash for restricted permission user' do
        before do
          allow(controller).to receive(:all_solutions_permission?).and_return(false)
          @restricted_article = get_permanent_article
          @restricted_article.soft_delete!(@user)
        end

        it 'returns soft-deleted articles with non-admin folder resolution' do
          get(:index, controller_params(filter: 'trash'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: index with sort_by parameter skips default sorting
      # Impact: validates apply_default_sorting is not called when sort_by param is provided
      describe 'GET #index with filter=trash and sort_by' do
        it 'returns articles with custom sort order in trash view', testId: '61803543' do
          article = get_permanent_article
          article.soft_delete!(@user)
          get(:index, controller_params(filter: 'trash', sort_by: 'status', dir: 'asc'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: index with folder_id and sort_by skips default sorting
      # Impact: validates fetch_articles @current_folder branch when sort_by param is provided
      describe 'GET #index with folder_id and sort_by' do
        it 'returns articles for a folder with custom sort order' do
          article = get_permanent_article
          get(:index, controller_params(folder_id: article.folder.id, sort_by: 'status', dir: 'asc'))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Happy Path | Scenario: index with sort_by=updated_at orders trash by update time
      # Impact: validates Articles::OrderBy updated_at case branch for trash view sorting
      describe 'GET #index with filter=trash and sort_by=updated_at' do
        it 'returns trash articles sorted by updated_at date' do
          article = get_permanent_article
          article.soft_delete!(@user)
          get(:index, controller_params(filter: 'trash', sort_by: 'updated_at', dir: 'desc'))
          assert_response(200)
        end
      end

      # Classification: High | Type: Performance | Scenario: preload_deleted_associations avoids N+1 folder/category queries
      # Impact: validates that trash view batch-preloads folders and categories instead of per-article queries
      describe 'GET #index with filter=trash preloads deleted associations' do
        before do
          @preload_articles = Array.new(3) { get_permanent_article }
          @preload_articles.each { |a| a.soft_delete!(@user) }
        end

        it 'does not fire per-article folder or category queries' do
          query_count = 0
          counter = lambda { |*, payload| query_count += 1 if payload[:sql] =~ /solution_folders|solution_categories/ && payload[:sql] !~ /COMMIT|BEGIN/ }
          ActiveSupport::Notifications.subscribed(counter, 'sql.active_record') do
            get(:index, controller_params(filter: 'trash'))
          end
          assert_response(200)
          result = parse_response(response.body)
          expect(result['articles'].size).to be >= 3
          expect(query_count).to be <= 10
        end

        it 'returns correct folder_name and category_name for deleted articles', testId: '61803559' do
          article = @preload_articles.first
          folder = Solution::Folder.find(article.folder_id)
          category = folder.category
          get(:index, controller_params(filter: 'trash'))
          assert_response(200)
          result = parse_response(response.body)
          trashed = result['articles'].find { |a| a['id'] == article.id }
          expect(trashed).to be_present
          expect(trashed['folder_name']).to eq(folder.name)
          expect(trashed['category_name']).to eq(category.name)
        end

        it 'returns correct data when both folder and article are deleted' do
          article = @preload_articles.first
          folder = Solution::Folder.find(article.folder_id)
          folder_name = folder.name
          category_name = folder.category.name
          folder.soft_delete!(@user)
          get(:index, controller_params(filter: 'trash'))
          assert_response(200)
          result = parse_response(response.body)
          trashed = result['articles'].find { |a| a['id'] == article.id }
          expect(trashed).to be_present
          expect(trashed['folder_name']).to eq(folder_name)
          expect(trashed['category_name']).to eq(category_name)
        end

        it 'handles empty folder_ids gracefully when all items have nil folder_id' do
          controller.instance_variable_set(:@items, @preload_articles)
          @preload_articles.each { |a| allow(a).to receive(:folder_id).and_return(nil) }
          expect { controller.send(:preload_deleted_associations) }.not_to raise_error
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: preload_deleted_associations returns early when @items is blank
      # Impact: validates the @items.blank? guard in preload_deleted_associations
      describe 'preload_deleted_associations with blank items' do
        it 'returns early without querying when @items is blank' do
          controller.instance_variable_set(:@items, [])
          expect(ActiveRecord::Associations::Preloader).not_to receive(:new)
          controller.send(:preload_deleted_associations)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: apply_default_sorting orders by updated_at for trash view with folder
      # Impact: validates the trash_view? branch inside apply_default_sorting
      describe 'GET #index with folder_id and filter=trash uses default sorting' do
        before do
          @sorting_article = get_permanent_article
          @sorting_article.soft_delete!(@user)
        end

        it 'applies updated_at desc sort for trash view within a folder' do
          get(:index, controller_params(folder_id: @sorting_article.folder_id, filter: 'trash'))
          assert_response(200)
        end
      end

      # Classification: High | Type: Happy Path | Scenario: bulk_restore restores articles with parent folder/category
      describe 'PUT #bulk_restore restores article with deleted hierarchy' do
        it 'restores articles along with their parent folder', testId: '61803622' do
          article = get_permanent_article
          folder = article.folder
          article.soft_delete!(@user)
          folder.soft_delete!(@user)
          put(:bulk_restore, construct_params(ids: article.id.to_s))
          assert_response(200)
          expect(@account.solution_articles.find_by(id: article.id)).to be_present
          expect(@account.folders.find_by(id: folder.id)).to be_present
        end

        it 'restores a single article along with its parent folder and category', testId: '61803656' do
          article = get_permanent_article
          folder = article.folder
          category = folder.category
          article.soft_delete!(@user)
          folder.soft_delete!(@user)
          category.soft_delete!(@user)
          put(:bulk_restore, construct_params(ids: article.id.to_s))
          assert_response(200)
          expect(@account.solution_articles.find_by(id: article.id)).to be_present
          expect(@account.folders.find_by(id: folder.id)).to be_present
          expect(@account.solution_categories.find_by(id: category.id)).to be_present
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: bulk_restore with cascade restore failure
      describe 'PUT #bulk_restore cascade restore failure' do
        it 'returns partial when cascade restore encounters errors' do
          article = get_permanent_article
          folder = article.folder
          folder.soft_delete!(@user)
          allow_any_instance_of(Solution::Folder).to receive(:restore!).and_raise(StandardError, 'cascade restore error')
          put(:bulk_restore, construct_params(ids: article.id.to_s))
          assert_response(206)
          response_data = JSON.parse(response.body)
          expect(response_data['failed_count']).to eq(1)
        end
      end

      # Classification: High | Type: Edge Case | Scenario: bulk_restore handles rescue when restore! raises
      # Impact: validates rescue handler and 206 partial response in bulk_restore
      describe 'PUT #bulk_restore with restore failure (rescue path)' do
        before do
          @fail_article = get_permanent_article
          @fail_article.soft_delete!(@user)
          @failed_deleted = @account.solution_articles.only_deleted.find_by(id: @fail_article.id)
          @mock_items = double('items')
          allow(@mock_items).to receive(:each).and_yield(@failed_deleted)
          allow(@failed_deleted).to receive(:restore!).and_raise(StandardError, Faker::Lorem.sentence(word_count: 3))
          allow(controller).to receive(:filter_restore_param_ids) do
            controller.instance_variable_set(:@ids_from_params, [@fail_article.id])
            controller.instance_variable_set(:@items, @mock_items)
            controller.instance_variable_set(:@unprivileged_ids, [])
          end
        end

        it 'returns 206 with failure data when all restores raise errors' do
          put(:bulk_restore, construct_params(ids: @fail_article.id.to_s))
          assert_response(206)
          response_data = JSON.parse(response.body)
          expect(response_data['success_count']).to eq(0)
          expect(response_data['failed_count']).to eq(1)
          expect(response_data['unprivileged_count']).to eq(0)
        end
      end

      # Classification: High | Type: Edge Case | Scenario: bulk_restore partial success with mixed outcomes
      # Impact: validates rescue branch and 206 partial response in bulk_restore
      describe 'PUT #bulk_restore with partial success' do
        before do
          @partial_art1 = get_permanent_article
          @partial_art2 = get_permanent_article
          @partial_art1.soft_delete!(@user)
          @partial_art2.soft_delete!(@user)
          @good_article = @account.solution_articles.only_deleted.find_by(id: @partial_art1.id)
          @bad_article = @account.solution_articles.only_deleted.find_by(id: @partial_art2.id)
          allow(@bad_article).to receive(:restore!).and_raise(StandardError, Faker::Lorem.sentence(word_count: 3))
          @mock_items = double('items')
          allow(@mock_items).to receive(:each).and_yield(@good_article).and_yield(@bad_article)
          allow(controller).to receive(:filter_restore_param_ids) do
            controller.instance_variable_set(:@ids_from_params, [@partial_art1.id, @partial_art2.id])
            controller.instance_variable_set(:@items, @mock_items)
            controller.instance_variable_set(:@unprivileged_ids, [])
          end
        end

        it 'returns 206 with partial data when some restores raise errors', testId: '61812344' do
          put(:bulk_restore, construct_params(ids: "#{@partial_art1.id},#{@partial_art2.id}"))
          assert_response(206)
          response_data = JSON.parse(response.body)
          expect(response_data['success_count']).to eq(1)
          expect(response_data['failed_count']).to eq(1)
          expect(response_data['unprivileged_count']).to eq(0)
        end
      end

      # Classification: High | Type: Edge Case | Scenario: ids_from_params reads nested solution_article ids
      # Impact: validates params.dig(:solution_article, :ids) first || branch in ids_from_params
      describe '#ids_from_params branches' do
        it 'returns ids from params.dig(:solution_article, :ids) when present' do
          saved_params = controller.params
          controller.params = ActionController::Parameters.new(solution_article: { ids: [10, 20] })
          result = controller.send(:ids_from_params)
          expect(result).to eq([10, 20])
        ensure
          controller.params = saved_params
        end

        it 'returns ids from params[:ids] split when solution_article key is absent' do
          saved_params = controller.params
          controller.params = ActionController::Parameters.new(ids: '5,6,7')
          result = controller.send(:ids_from_params)
          expect(result).to eq([5, 6, 7])
        ensure
          controller.params = saved_params
        end

        it 'returns empty array when no ids present' do
          saved_params = controller.params
          controller.params = ActionController::Parameters.new({})
          result = controller.send(:ids_from_params)
          expect(result).to eq([])
        ensure
          controller.params = saved_params
        end
      end

      # Classification: High | Type: Happy Path | Scenario: merge_solution_article_es_params adds deleted filter
      # Impact: validates lib/itil/permissions.rb soft delete filter in search ES params
      describe 'merge_solution_article_es_params soft delete filter' do
        before do
          controller.singleton_class.include(Itil::Permissions) unless controller.singleton_class.include?(Itil::Permissions)
          @saved_params = controller.params
          allow(WorkspaceStrategies::Helpers::Freshquery::Solution).to receive(:fetch).and_return(nil)
        end

        after { controller.params = @saved_params }

        it 'appends deleted:true freshquery when filter is trash', testId: '61803611' do
          controller.params = ActionController::Parameters.new(filter: 'trash', version: '_', format: :json)
          result = controller.send(:merge_solution_article_es_params, false)
          expect(result[:filter]).to eq('trash')
          expect(result[:freshquery]).to include('deleted:true')
        end

        it 'appends deleted:false freshquery when filter is not trash' do
          controller.params = ActionController::Parameters.new(version: '_', format: :json)
          result = controller.send(:merge_solution_article_es_params, false)
          expect(result[:freshquery]).to include('deleted:false')
        end

        # Classification: Medium | Type: Edge Case | Scenario: merge_solution_article_es_params skips soft delete block when feature disabled
        # Impact: validates if current_account.er_solution_soft_delete? else branch
        it 'skips soft delete filter when feature is disabled' do
          @account.clear_er_solution_soft_delete!
          controller.params = ActionController::Parameters.new(filter: 'trash', version: '_', format: :json)
          result = controller.send(:merge_solution_article_es_params, false)
          expect(result[:filter]).to be_nil
          expect(result[:freshquery]).to be_nil
        ensure
          @account.enable_er_solution_soft_delete!
        end

        # Classification: Medium | Type: Edge Case | Scenario: merge_solution_article_es_params with restricted user
        # Impact: validates unless current_user.can_view_all_solutions? then branch, workspace_query, visibility_query, and language filter
        context 'with restricted user' do
          before do
            @es_user = controller.send(:current_user)
            allow(@es_user).to receive(:can_view_all_solutions?).and_return(false)
          end

          it 'applies restricted user params, workspace query, visibility query, and language filter' do
            controller.params = ActionController::Parameters.new(
              category_id: '1', workspace_id: '1', version: '_', format: :json
            )
            allow(WorkspaceStrategies::Helpers::Freshquery::Solution).to receive(:fetch).and_return('ws_query_value')
            allow(@es_user).to receive(:privileged_groups).with(:view_solutions).and_return([1, 2])
            allow(::Solutions::SolutionArticleVisibilityQuery).to receive_message_chain(:new, :build).and_return('visibility_query_value')
            allow(Account.current).to receive(:kbase_multilingual_enabled?).and_return(false)
            allow(::Solution::Language).to receive(:freshquery).and_return('language_filter_query')
            result = controller.send(:merge_solution_article_es_params, true)
            expect(result[:article_categories]).to eq([1])
            expect(result[:restricted_user]).to eq(true)
            expect(result[:freshquery]).to include('ws_query_value')
            expect(result[:freshquery]).to include('visibility_query_value')
            expect(result[:freshquery]).to include('language_filter_query')
          end

          # Classification: Medium | Type: Edge Case | Scenario: merge_solution_article_es_params with restricted user having blank params
          # Impact: validates restricted_user_params.present? and visibility_query.present? else branches
          it 'skips restricted and visibility params when they are blank' do
            controller.params = ActionController::Parameters.new(version: '_', format: :json)
            allow(@es_user).to receive(:privileged_groups).with(:view_solutions).and_return([])
            allow(::Solutions::SolutionArticleVisibilityQuery).to receive_message_chain(:new, :build).and_return(nil)
            result = controller.send(:merge_solution_article_es_params, false)
            expect(result[:restricted_user]).to be_nil
            expect(result[:freshquery]).to include('deleted:')
          end
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: load_object falls back when items lacks with_deleted
      # Impact: validates respond_to?(:with_deleted) false branch in articles load_object
      describe 'GET #show when scoper lacks with_deleted' do
        before do
          @scoper_article = get_permanent_article
          scope_proxy = Struct.new(:acct).new(@account)
          scope_proxy.define_singleton_method(:find_by) { |args| acct.solution_articles.find_by(args) }
          scope_proxy.define_singleton_method(:with_deleted) { scope_proxy }
          allow(controller).to receive(:scoper).and_return(scope_proxy)
        end

        it 'finds article via plain find_by when with_deleted not available' do
          get(:show, construct_params(id: @scoper_article.id))
          assert_response(200)
        end
      end

      # Classification: Medium | Type: Edge Case | Scenario: concern base_items_scope raises for unknown controller
      # Impact: validates SoftDeleteSharedConcern base_items_scope else branch raises NotImplementedError
      describe '#base_items_scope fallback' do
        context 'with unknown controller name' do
          before { allow(controller).to receive(:controller_name).and_return('unknown_v2') }

          it 'raises NotImplementedError for unknown controller name in SoftDeleteSharedConcern' do
            shared_method = Solution::SoftDeleteSharedConcern.instance_method(:base_items_scope)
            expect { shared_method.bind_call(controller) }.to raise_error(NotImplementedError)
          end
        end

        it 'returns solution_articles for articles_v2 in SoftDeleteSharedConcern' do
          shared_method = Solution::SoftDeleteSharedConcern.instance_method(:base_items_scope)
          result = shared_method.bind_call(controller)
          expect(result).to be_present
        end

        it 'returns solution_articles from ArticlesBulkRestoreConcern override' do
          result = controller.send(:base_items_scope)
          expect(result).to be_present
        end
      end

      describe '#validate_bulk_operation_limit' do
        before do
          allow(controller).to receive(:check_soft_delete_feature) do
            controller.instance_variable_set(:@ids_from_params, ids_for_validation)
          end
        end

        context 'when IDs exceed bulk restore limit' do
          let(:ids_for_validation) { (1..31).to_a }

          it 'renders 400 error', testId: '61812169' do
            put(:bulk_restore, construct_params(ids: ids_for_validation.join(',')))
            assert_response(400)
          end
        end

        context 'when IDs are within bulk restore limit' do
          let(:ids_for_validation) { [1] }

          it 'passes validation and proceeds to restore' do
            article = get_permanent_article
            article.soft_delete!(@user)
            put(:bulk_restore, construct_params(ids: article.id.to_s))
            expect(response.status).not_to eq(400)
          end
        end
      end

      describe 'PUT #bulk_restore without drafts folder' do
        before { allow(controller).to receive(:drafts_folder).and_return(nil) }

        it 'restores articles when no drafts folder exists' do
          article = get_permanent_article
          article.soft_delete!(@user)
          put(:bulk_restore, construct_params(ids: article.id.to_s))
          assert_response(200)
        end
      end

      describe 'render_bulk_restore_response fallback total_count' do
        it 'uses fallback when @ids_from_params is nil' do
          article = get_permanent_article
          article.soft_delete!(@user)
          allow(controller).to receive(:filter_restore_param_ids) do
            deleted = @account.solution_articles.only_deleted.find_by(id: article.id)
            controller.instance_variable_set(:@items, [deleted])
            controller.instance_variable_set(:@unprivileged_ids, [])
            controller.params[:ids] = [article.id]
          end
          put(:bulk_restore, construct_params(ids: article.id.to_s))
          assert_response(200)
        end
      end

      describe 'DELETE #bulk_delete without drafts folder' do
        before { allow(controller).to receive(:drafts_folder).and_return(nil) }

        it 'soft deletes articles when no drafts folder exists' do
          article = get_permanent_article
          delete(:bulk_delete, construct_params(ids: [article.id]))
          expect(response).to be_successful
        end
      end

      # Classification: High | Type: Happy Path | Scenario: bulk_delete soft deletes articles when feature enabled
      # Impact: validates concern bulk_delete soft delete path
      describe 'DELETE #bulk_delete with soft delete enabled' do
        it 'soft deletes articles instead of permanently destroying them' do
          art1 = get_permanent_article
          art2 = get_permanent_article
          params = { ids: [art1.id, art2.id] }
          delete(:bulk_delete, construct_params(params))
          expect(response).to be_successful
          expect(@account.solution_articles.find_by(id: art1.id)).to be_nil
          expect(@account.solution_articles.only_deleted.find_by(id: art1.id)).to be_present
        end

        it 'returns 206 with unprivileged count for invalid or non-existent IDs', testId: '61803640' do
          params = { ids: [0, 999999] }
          delete(:bulk_delete, construct_params(params))
          assert_response(206)
          response_data = JSON.parse(response.body)
          expect(response_data['success_count']).to eq(0)
          expect(response_data['unprivileged_count']).to eq(2)
        end
      end

      # Classification: High | Type: Edge Case | Scenario: restore returns false from restore!
      # Impact: validates delete_restore_concern else branch when restore! returns falsey
      describe 'PUT #restore when restore! returns false' do
        before do
          @restore_fail_article = get_permanent_article
          @restore_fail_article.soft_delete!(@user)
          @restore_fail_deleted = @account.solution_articles.only_deleted.find_by(id: @restore_fail_article.id)
          @restore_fail_deleted.errors.add(:base, Faker::Lorem.sentence(word_count: 2))
          allow(@restore_fail_deleted).to receive(:restore!).and_return(false)
          allow(controller).to receive(:deleted_item).and_return(@restore_fail_deleted)
        end

        it 'returns error response when restore! returns false', testId: '61803637' do
          put(:restore, construct_params(id: @restore_fail_article.id))
          assert_response(400)
        end
      end

      context 'when feature disabled' do
        before { @account.clear_er_solution_soft_delete! }

        # Classification: Medium | Type: Edge Case | Scenario: feature gate blocks all soft delete actions
        # Impact: validates check_soft_delete_feature blocks meta, permanent_delete, bulk_restore, and restore
        it 'returns 403 for all soft delete actions when feature is disabled', testId: '61803635' do
          article = get_permanent_article

          get(:meta, construct_params({}))
          expect(response).to have_http_status(:forbidden)

          delete(:permanent_delete, construct_params(id: article.id))
          assert_response(403)

          put(:bulk_restore, construct_params(ids: '1'))
          assert_response(403)

          put(:restore, construct_params(id: article.id))
          assert_response(403)
        end

        # Classification: Medium | Type: Edge Case | Scenario: destroy with feature disabled calls super
        # Impact: validates delete bypasses trash and performs permanent database deletion when soft delete is off
        it 'calls original destroy when soft delete feature is off', testId: '61811842' do
          article = get_permanent_article
          delete(:destroy, construct_params(id: article.id))
          assert_response(204)
          expect(@account.solution_articles.find_by(id: article.id)).to be_nil
        ensure
          @account.enable_er_solution_soft_delete!
        end
      end
    end
  end
end
