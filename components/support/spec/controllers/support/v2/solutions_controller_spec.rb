# frozen_string_literal: true

require 'spec_helper'
describe Support::V2::SolutionsController do
  include SolutionsHelper
  include APIAuthHelper
  include MobileHelper
  include WorkspacesHelper

  setup :activate_authlogic
  before_all do
    @index_keys = %w[articles categories]
    @show_keys = %w[categories folders meta]
    @folder_keys = %w[id name category_id articles articles_count sub_folders_count subfolders]
    @popular_articles_keys = %w[id title external_url description]
    @categories_keys = %w[id name folders_count]
  end
  
  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end
  
  describe '#index' do
    shared_context '#index' do
      it 'responds with solutions home json' do
        log_in(user)
        get :index, format: :json
        json_response = parse_json(response)
        expect(response).to have_http_status(:ok)
        expect(json_response.keys).to match_array(@index_keys)
        expect(json_response['articles']['popular'].first.keys).to match_array(@popular_articles_keys)
        expect(json_response['categories'].first.keys).to match_array(@categories_keys)
      end

      context 'when exclude=categories is passed' do
        it 'responds with articles only' do
          log_in(user)
          get :index, format: :json, params: { exclude: 'categories' }
          expect(json_response.keys).to match_array(['articles'])
        end
      end
    end

    context 'when account mode is ITSM' do
      before { 5.times { quick_create_article } }

      let(:user) { create_dummy_customer }

      include_context '#index'
    end

    context 'when account mode is MSP', account_mode: :msp do
      let(:workspace) { @account.global_workspace_from_cache }
      let(:user) { add_new_user(@account, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

      before do
        workspace.make_current
        5.times do
          category = create_category(workspace_id: workspace.display_id)
          folder = create_folder(category_id: category.id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], workspace_id: workspace.display_id)
          create_article(status: 2, folder_id: folder.id, art_type: 1, source: 1)
        end
      end

      include_context '#index'
    end
  end

  context 'when any special characters are given in the article title or description' do
    it 'responds with same special characters' do
      log_in(create_dummy_customer)
      article = create_article(title: 'hello    ..>', description: 'description with < and > and space   ..', status: 2, folder_id: create_folder(category_id: create_category.id).id, art_type: 1, source: 1)
      get :index, format: :json
      json_response = parse_json(response)
      expect(response).to have_http_status(:ok)
      expect(json_response['articles']['popular'].last['title']).to eq(article.title)
      expect(json_response['articles']['popular'].last['description']).to eq(article.desc_un_html)
    end
  end

  context 'when any special characters are given in the article title with empty description' do
    it 'responds with same special characters' do
      log_in(create_dummy_customer)
      article = create_article(title: 'hello    ..>', description: ' ', status: 2, folder_id: create_folder(category_id: create_category.id).id, art_type: 1, source: 1)
      get :index, format: :json
      json_response = parse_json(response)
      expect(response).to have_http_status(:ok)
      expect(json_response['articles']['popular'].last['title']).to eq(article.title)
      expect(json_response['articles']['popular'].last['description']).to eq('')
    end
  end

  describe '#show' do
    before_all do
      @folder = create_folder(category_id: create_category(is_default: false).id)
      @article = create_article(status: 2, folder_id: @folder.id)
    end
    context 'when category is found' do
      it 'responds with folders belonging to the category and all categories' do
        log_in(create_dummy_customer)
        get :show, format: :json, params: { category_id: @folder.category_id }
        expect(response).to have_http_status(:ok)
        expect(parse_json(response).keys).to match_array(@show_keys)
        expect(parse_json(response)['folders'].first.keys).to match_array(@folder_keys)
      end
      context 'when exclude=categories is passed' do
        it 'responds with folders belonging to the category only' do
          log_in(create_dummy_customer)
          get :show, format: :json, params: { exclude: 'categories', category_id: @folder.category_id }
          expect(response).to have_http_status(:ok)
          expect(parse_json(response).keys).to match_array(%w[folders meta])
          expect(parse_json(response)['folders'].first.keys).to match_array(@folder_keys)
        end
      end
    end

    context 'when any special characters are given in the article title or description' do
      it 'responds with same special characters' do
        log_in(create_dummy_customer)
        category = create_category
        article = create_article(title: 'hello    ..>', description: 'description with < and > and space   ..', status: 2, folder_id: create_folder(category_id: category.id).id, art_type: 1, source: 1)
        get :show, format: :json, params: { category_id: category.id }
        json_response = parse_json(response)
        expect(response).to have_http_status(:ok)
        expect(json_response['folders'].first['articles'].last['title']).to eq(article.title)
        expect(json_response['folders'].first['articles'].last['description']).to eq(article.desc_un_html)
      end
    end

    context 'when category is not found' do
      it 'responds with not found' do
        log_in(create_dummy_customer)
        get :show, format: :json, params: { category_id: -1 }
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'Multilingual Enabled' do
    before_all do
      enable_kbase_multilingual_feature
      @folder = create_folder(category_id: create_category.id)
      @article = create_article(status: 2, folder_id: @folder.id)
      @child_article = create_child_article(status: 2, folder_id: @folder.id)
    end

    context 'when category is found' do
      context "when the user's language is not the account's primary language" do
        it 'should display translated articles with fallback to primary articles' do
          customer = create_dummy_customer
          customer.update(language: 'fr')
          log_in(customer)
          get :show, format: :json, params: { category_id: @folder.category_id }
          response_ids = parse_json(response)['folders'].map { |folder| folder['articles'] }.flatten.map { |article| article['id'] }
          expect([@article.id, @child_article.id]).to match_array(response_ids)
          expect(response).to have_http_status(:ok)
          customer.update(language: 'en')
        end
      end

      context "when the user's language is same as the account's primary language" do
        it 'should display primary articles' do
          log_in(create_dummy_customer)
          get :show, format: :json, params: { category_id: @folder.category_id }
          response_ids = parse_json(response)['folders'].map { |folder| folder['articles'] }.flatten.map { |article| article['id'] }
          expect([@article.id, @child_article.parent_id]).to match_array(response_ids)
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end
end
