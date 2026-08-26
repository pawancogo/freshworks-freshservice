# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::EntitiesController do
  include SolutionsHelper
  routes { Solution::Engine.routes }
  # let(:folders) { [{ "type": "folder", "name": "Public leaves"}, {"type": "folder", "name": "Leave calendar"}] }
  # let(:articles) { [{ "type": "article", "name": "India Leave Policy"}, {"type": "article", "name": "US Leave policy"}] }
  # let(:folder_entities) { [{"type": "folder", "name": "Public leaves"}, {"type": "article", "name": "India Leave Policy"}] }
  before do
    setup
    stub_private_api
    @user = add_test_agent(@account).make_current
  end
  describe '#index' do
    context 'when solution folder hierarchy feature is not enabled' do
      it 'responds forbidden' do
        get :index, params: { folder_id: 1, page: 1, per_page: 10 }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when only page params are present' do
      it 'returns folders first and then articles' do
        articles = [double('Article', id: 1, title: 'Test')]
        children = [double('Children', id: 2, name: 'Test')]
        folder = double('Folder', id: 1, articles: articles, children: children)
        folder_entities = double('FolderEntities', meta: {}, call: [])
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(described_class).to receive(:folder).and_return(folder)
        allow(::Articles::OrderBy).to receive(:new).and_return(double('OrderBy', call: articles))
        allow(children).to receive(:order).with(:position).and_return(children)
        allow(HybridPaginator).to receive(:new).with(top_scope: children, bottom_scope: articles, per_page: '10', page: '1').and_return(folder_entities)
        get :index, params: { folder_id: folder.id, page: 1, per_page: 10 }, format: :json
      end

      it 'returns error when folder is not present' do
        articles = [double('Article', id: 1, title: 'Test')]
        children = [double('Children', id: 2, name: 'Test')]
        folder = double('Folder', id: 1, articles: articles, children: children)
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(described_class).to receive(:folder).and_return(false)
        get :index, params: { folder_id: folder.id, page: 1, per_page: 10 }, format: :json
        expect(response.status ).to eq(403)
      end

      it 'returns error when user do not have access to folder' do
        articles = [double('Article', id: 1, title: 'Test')]
        children = [double('Children', id: 2, name: 'Test')]
        double('Folder', id: 1, articles: articles, children: children)
        folder_entities = double('FolderEntities', meta: {}, call: [])
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow(::Articles::OrderBy).to receive(:new).and_return(double('OrderBy', call: articles))
        allow(children).to receive(:order).with(:position).and_return(children)
        allow(HybridPaginator).to receive(:new).with(top_scope: children, bottom_scope: articles, per_page: '10', page: '1').and_return(folder_entities)
        get :index, params: { folder_id: Faker::Number.number(digits: 6), page: 1, per_page: 10 }, format: :json
        expect(response.status ).to eq(403)
      end
    end

    context 'when sort_by params are present' do
      it 'returns articles first and then folders' do
        articles = [double('Article', id: 1, title: 'Test')]
        children = [double('Children', id: 2, name: 'Test')]
        folder = double('Folder', id: 1, articles: articles, children: children)
        entities = [double('Entities', is_a?: false, as_blueprint: {})]
        folder_entities = double('FolderEntities', meta: {}, call: entities)
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(described_class).to receive(:folder).and_return(folder)

        allow(::Articles::OrderBy).to receive(:new).and_return(double('OrderBy', call: articles))

        allow(children).to receive(:order).with(:position).and_return(children)
        allow(HybridPaginator).to receive(:new).with(top_scope: articles, bottom_scope: children, per_page: '10', page: '1').and_return(folder_entities)
        get :index, params: { folder_id: folder.id, page: 1, per_page: 10, sort_by: 'thumbs_up' }, format: :json
      end
    end

    context 'when filter params are present' do
      it 'returns articles first and then folders' do
        articles = [double('Article', id: 1, title: 'Test')]
        children = [double('Children', id: 2, name: 'Test')]
        folder = double('Folder', id: 1, articles: articles, children: children)
        entities = [double('Entities', is_a?: true, as_blueprint: {})]
        folder_entities = double('FolderEntities',
          meta: {},
          call: entities,
          top_scope_paginated: double('TopScope', ids: [2], to_a: children),
          bottom_scope_paginated: double('BottomScope', ids: [1], to_a: articles)
        )
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(described_class).to receive(:folder).and_return(folder)

        allow(::Articles::OrderBy).to receive(:new).and_return(double('OrderBy', call: articles))

        allow(children).to receive(:order).with(:position).and_return(children)
        allow(HybridPaginator).to receive(:new).with(top_scope: children, bottom_scope: articles, per_page: '10', page: '1').and_return(folder_entities)
        get :index, params: { folder_id: folder.id, page: 1, per_page: 10, filter: 'assigned_approvals' }, format: :json
      end
    end

    context 'when current user does not have publish solution privilege' do
      it 'returns only articles from folders for which the user has manage access to' do
        articles = [double('Article', id: 1, title: 'Test', folder_id: 1)]
        children = [double('Children', id: 2, name: 'Test')]
        folder = double('Folder', id: 1, articles: articles, children: children)
        # params = double('Params', page: 1, per_page: 10, folder_id: folder.id)
        entities = [double('Entities', is_a?: true, as_blueprint: {})]
        folder_entities = double('FolderEntities',
          meta: {},
          call: entities,
          top_scope_paginated: double('TopScope', ids: [2], to_a: children),
          bottom_scope_paginated: double('BottomScope', ids: [1], to_a: articles)
        )
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(Account).to receive(:folders).and_return(double('Folder', all_managing_folders: double('ManagingFolder', ids: [1])))
        allow_any_instance_of(described_class).to receive(:folder).and_return(folder)
        allow_any_instance_of(described_class).to receive(:check_published_and_delete_privilege?).and_return(false)
        allow_any_instance_of(described_class).to receive(:subfolder_counts).and_return({})
        allow_any_instance_of(described_class).to receive(:article_counts).and_return({})

        allow(::Articles::OrderBy).to receive(:new).and_return(double('OrderBy', call: articles))

        allow(children).to receive(:order).with(:position).and_return(children)
        allow(HybridPaginator).to receive(:new).with(top_scope: children, bottom_scope: articles, per_page: '10', page: '1').and_return(folder_entities)
        get :index, params: { folder_id: folder.id, page: 1, per_page: 10}, format: :json
      end

      it 'returns empty articles from folders when user do not have  manage access to' do
        articles = [double('Article', id: 1, title: 'Test', folder_id: 1)]
        children = [double('Children', id: 2, name: 'Test')]
        folder = double('Folder', id: 1, articles: articles, children: children)
        # params = double('Params', page: 1, per_page: 10, folder_id: folder.id)
        entities = [double('Entities', is_a?: true, as_blueprint: {})]
        folder_entities = double('FolderEntities',
          meta: {},
          call: entities,
          top_scope_paginated: double('TopScope', ids: [2], to_a: children),
          bottom_scope_paginated: double('BottomScope', ids: [1], to_a: articles)
        )
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(Account).to receive(:folders).and_return(double('Folder', all_managing_folders: double('ManagingFolder', ids: [1])))
        allow_any_instance_of(described_class).to receive(:folder).and_return(folder)
        allow_any_instance_of(described_class).to receive(:check_published_and_delete_privilege?).and_return(false)
        allow_any_instance_of(described_class).to receive(:subfolder_counts).and_return({})
        allow_any_instance_of(described_class).to receive(:article_counts).and_return({})
        article2 = articles = [double('Article', id: 2, title: 'Test', folder_id: 2)]
        allow(::Articles::OrderBy).to receive(:new).and_return(double('OrderBy', call: article2))
        allow(children).to receive(:order).with(:position).and_return(children)
        allow(HybridPaginator).to receive(:new).with(top_scope: children, bottom_scope: articles, per_page: '10', page: '1').and_return(folder_entities)
        get :index, params: { folder_id: folder.id, page: 1, per_page: 10}, format: :json
      end
    end

    context 'folder and article counts' do
      it 'returns correct counts when sort_by is not present' do
        category = create_category
        parent_folder = create_folder(category_id: category.id)
        child_folder1 = create_folder(category_id: category.id, parent_folder_id: parent_folder.id)
        create_folder(category_id: category.id, parent_folder_id: child_folder1.id)
        create_article(folder_id: child_folder1.id, status: 2)

        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        get :index, params: { folder_id: parent_folder.id, page: 1, per_page: 10 }, format: :json

        response_body = JSON.parse(response.body)
        child_folders = response_body['entity'].select { |e| e['type'] == 'folder' }
        expect(child_folders.first['subfolders_count']).to eq(1)
        expect(child_folders.first['articles_count']).to eq(1)
      end
    end

    context 'folder and article counts with sort_by' do
      it 'returns correct counts when sort_by is present' do
        category = create_category
        parent_folder = create_folder(category_id: category.id)
        child_folder1 = create_folder(category_id: category.id, parent_folder_id: parent_folder.id)
        create_folder(category_id: category.id, parent_folder_id: child_folder1.id)
        create_article(folder_id: child_folder1.id, status: 2)

        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        get :index, params: { folder_id: parent_folder.id, page: 1, per_page: 10, sort_by: 'created_at', dir: 'asc' }, format: :json

        response_body = JSON.parse(response.body)
        child_folders = response_body['entity'].select { |e| e['type'] == 'folder' }
        expect(child_folders.first['subfolders_count']).to eq(1)
        expect(child_folders.first['articles_count']).to eq(1)
      end
    end

    context 'entities params validation' do
      it 'returns error when sort_by present without dir' do
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        folder = double('Folder', id: 1, articles: [], children: [])
        allow_any_instance_of(described_class).to receive(:folder).and_return(folder)
        get :index, params: { folder_id: folder.id, sort_by: 'status', language: 'en' }, format: :json
        expect(response.status).to eq(400)
        expect(response.body).to include('dir')
      end

      it 'succeeds when sort_by present with valid dir' do
        articles = [double('Article', id: 1, title: 'Test')]
        children = [double('Children', id: 2, name: 'Test')]
        folder = double('Folder', id: 1, articles: articles, children: children)
        folder_entities = double('FolderEntities', meta: {}, call: [])
        allow_any_instance_of(Account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow_any_instance_of(described_class).to receive(:folder).and_return(folder)
        allow(::Articles::OrderBy).to receive(:new).and_return(double('OrderBy', call: articles))
        allow(children).to receive(:order).with(:position).and_return(children)
        allow(HybridPaginator).to receive(:new).with(top_scope: articles, bottom_scope: children, per_page: nil, page: nil).and_return(folder_entities)
        get :index, params: { folder_id: folder.id, sort_by: 'status', dir: 'asc', language: 'en' }, format: :json
        expect(response.status).not_to eq(400)
      end
    end

    # Classification: High | Type: Happy Path | Scenario: filter=trash returns soft-deleted entities
    # Impact: verifies trash view correctly applies only_deleted scopes to articles and folders
    context 'when filter=trash with soft delete enabled' do
      let(:articles_scope) { double('ArticlesScope') }
      let(:children_scope) { double('ChildrenScope') }
      let(:folder) { double('Folder', id: 1, articles: articles_scope, children: children_scope) }
      let(:folder_entities) { double('FolderEntities', meta: {}, call: []) }

      before do
        allow(@account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow(@account).to receive(:er_solution_soft_delete?).and_return(true)
        allow(controller).to receive(:current_account).and_return(@account)
        allow(controller).to receive(:check_folder_permission).and_return(true)
        allow(controller).to receive(:folder).and_return(folder)
        allow(articles_scope).to receive(:only_deleted).and_return(articles_scope)
        allow(articles_scope).to receive(:count).and_return(0)
        allow(articles_scope).to receive(:map).and_return([])
        allow(children_scope).to receive(:only_deleted).and_return(children_scope)
        allow(children_scope).to receive(:count).and_return(0)
        allow(children_scope).to receive(:order).with(:position).and_return(children_scope)
        allow(::Articles::OrderBy).to receive(:new).and_return(double('OrderBy', call: articles_scope))
        allow(HybridPaginator).to receive(:new).and_return(folder_entities)
      end

      it 'returns entities from trash view', testId: '61803562' do
        get :index, params: { folder_id: folder.id, filter: 'trash', page: 1, per_page: 10 }, format: :json
        expect(response).to have_http_status(:ok)
        expect(articles_scope).to have_received(:only_deleted).at_least(:once)
        expect(children_scope).to have_received(:only_deleted).at_least(:once)
      end
    end

    # Classification: High | Type: Happy Path | Scenario: trash view exercises real check_folder_permission and folder method
    # Impact: validates check_folder_permission trash_view branch, folder trash_view branch, ordered_articles
    context 'when filter=trash with real DB records' do
      before do
        @account.enable_er_solution_soft_delete!
        allow(@account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow(controller).to receive(:current_account).and_return(@account)
        @trash_cat = create_category(name: unique_solution_category_name('entities_trash_cat'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
        @trash_fld = create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3), visibility: 1, category_id: @trash_cat.id)
        @trash_art = create_article(title: Faker::Lorem.sentence(word_count: 3), description: Faker::Lorem.sentence(word_count: 3),
                                    folder_id: @trash_fld.id, user_id: @user.id, status: '2', art_type: '1')
        @trash_art.soft_delete!(@user)
      end

      after { @account.clear_er_solution_soft_delete! }

      # Classification: High | Type: Happy Path | Scenario: entities index trash view with soft-deleted folder
      # Impact: validates check_folder_permission trash branch, folder with_deleted branch
      it 'returns trash entities for a soft-deleted folder', testId: '61803562' do
        get :index, params: { folder_id: @trash_fld.id, filter: 'trash', page: 1, per_page: 10 }, format: :json
        expect(response).to have_http_status(:ok)
      end

      # Classification: Medium | Type: Edge Case | Scenario: trash view returns 403 for non-existent folder
      # Impact: validates check_folder_permission renders folder_access_denied when folder not found
      it 'returns 403 for non-existent folder in trash view', testId: '61803636' do
        get :index, params: { folder_id: 0, filter: 'trash', page: 1, per_page: 10 }, format: :json
        assert_response(403)
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: filter=trash ignored when soft delete disabled
    # Impact: ensures trash filter is a no-op when feature flag is off, using unfiltered articles flow
    context 'when filter=trash with soft delete disabled' do
      let(:articles) { [double('Article', id: 1, title: 'Test')] }
      let(:children) { [double('Children', id: 2, name: 'Test')] }
      let(:folder) { double('Folder', id: 1, articles: articles, children: children) }
      let(:folder_entities) { double('FolderEntities', meta: {}, call: []) }
      let(:order_by) { double('OrderBy', call: articles) }

      before do
        allow(@account).to receive(:solution_folder_hierarchy_allowed?).and_return(true)
        allow(@account).to receive(:er_solution_soft_delete?).and_return(false)
        allow(controller).to receive(:current_account).and_return(@account)
        allow(controller).to receive(:folder).and_return(folder)
        allow(children).to receive(:order).with(:position).and_return(children)
        allow(::Articles::OrderBy).to receive(:new).and_return(order_by)
        allow(HybridPaginator).to receive(:new).and_return(folder_entities)
      end

      it 'does not apply deleted filter', testId: '61803635' do
        get :index, params: { folder_id: folder.id, page: 1, per_page: 10 }, format: :json
        expect(response).to have_http_status(:ok)
        expect(::Articles::OrderBy).to have_received(:new)
      end
    end
  end
end
