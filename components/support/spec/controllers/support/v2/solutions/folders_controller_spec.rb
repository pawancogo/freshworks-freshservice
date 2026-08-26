# frozen_string_literal: true

require 'spec_helper'
describe Support::V2::Solutions::FoldersController do
  include SolutionsHelper
  include APIAuthHelper

  setup :activate_authlogic
  def test_category
    create_category(name: "category #{Time.now.to_i}#{rand(10**8)}",
                    description: "desc", is_default: false)
  end

  def test_folder(category:, visibility: :anyone, parent_id: nil)
    create_folder(name: "folder #{Time.now.to_i}#{rand(10**8)}",
                  description: "desc", category_id: category.id,
                  visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[visibility], parent_id: parent_id)
  end

  def test_article(folder:, status: :published, type: :permanent)
    create_article(title: "article #{Time.now.to_i}#{rand(10**8)}",
                   folder_id: folder.id, description: "new test article",
                   status: Solution::Constants::STATUS_KEYS_BY_TOKEN[status],
                   art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[type])
  end

  def test_folder_hierarchy
    @category = create_category
    @folder = create_folder(category_id: @category.id)
    @sub_folder1 = create_folder(category_id: @category.id, parent_folder_id: @folder.id)
    @sub_folder2 = create_folder(category_id: @category.id, parent_folder_id: @folder.id)
    @article = create_article(status: 2, folder_id: @folder.id)
  end

  before_all do
    @show_keys = %w[additional_meta folder meta]
    @folder_keys = %w[id name category articles articles_count subfolders_count]
    @show_article_keys = %w[id title modified_at external_url description]
    @error_keys = ['error']
  end
  
  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe 'parent_path' do
    it 'returns the ancestry path in order Ascending' do
      log_in(create_dummy_customer)
      category1 = create_category(name: "category #{Time.now.to_i}#{rand(10**8)}", description: 'desc', is_default: false)
      folder1 = test_folder(category: category1, visibility: :logged_users)
      folder2 = test_folder(category: category1, visibility: :logged_users, parent_id: folder1.id)
      folder3 = test_folder(category: category1, visibility: :logged_users, parent_id: folder2.id)
      get :parent_path, params: { id: folder3.id }, format: :json
      json_response = JSON.parse(response.body)
      expect(response).to have_http_status(:ok)
      expect(json_response['folders'][0]['id']).to  eq(folder3.id)
    end

    context 'when folder is not visible to user' do
      it 'responds forbidden' do
        log_in(create_dummy_customer)
        get :parent_path, params: { id: test_folder(category: test_category, visibility: :agents).id }, format: :json
        expect(response).to have_http_status(:forbidden)
        expect(parse_json(response).keys).to match_array(@error_keys)
      end
    end
  end

  describe '#show' do
    context 'when logged in' do
      context 'when folder is visible to user' do
        it 'responds with folder and articles' do
          log_in(create_dummy_customer)
          folder = test_folder(category: test_category, visibility: :logged_users)
          3.times { test_article(folder: folder) }
          get :show, params: { id: folder.id }, format: :json
          expect(response).to have_http_status(:ok)
          json_response = parse_json(response)
          expect(json_response.keys).to match_array(@show_keys)
          expect(json_response['folder'].keys).to match_array(@folder_keys)
          expect(json_response['folder']['articles'].first.keys).to match_array(@show_article_keys)
        end
      end
      context 'when any special characters are given in the article title or description' do
        it 'responds with same special characters' do
          log_in(create_dummy_customer)
          folder = test_folder(category: test_category, visibility: :logged_users)
          article = create_article(title: 'hello    ..>', description: 'description with < and > and space   ..', status: 2, folder_id: folder.id, art_type: 1, source: 1)
          get :show, params: { id: folder.id }, format: :json
          json_response = parse_json(response)
          expect(response).to have_http_status(:ok)
          expect(json_response['folder']['articles'].last['title']).to eq(article.title)
          expect(json_response['folder']['articles'].last['description']).to eq(article.desc_un_html)
        end
      end
      context 'when load entities is enabled and other folders are excluded' do
        it 'renders response with folder entities and not include other folders' do
          log_in(create_dummy_customer)
          folder = test_folder(category: test_category, visibility: :logged_users)
          3.times { test_article(folder: folder) }
          get :show, params: { id: folder.id, includes: 'entities', exclude: 'other-folders' }, format: :json
          expect(response).to have_http_status(:ok)
        end
      end
      context 'when folder is not visible to user' do
        it 'responds forbidden' do
          log_in(create_dummy_customer)
          get :show, params: { id: test_folder(category: test_category, visibility: :agents).id }, format: :json
          expect(response).to have_http_status(:forbidden)
          expect(parse_json(response).keys).to match_array(@error_keys)
        end
      end
    end
    context 'when logged out' do
      context 'when open_solutions is enabled' do
        before { @account.features.reload.open_solutions.create }
        context 'when folder visibility is "anyone"' do
          it 'responds with folder and articles' do
            folder = test_folder(category: test_category, visibility: :anyone)
            3.times { test_article(folder: folder) }
            get :show, params: { id: folder.id }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response.keys).to match_array(@show_keys)
            expect(json_response['folder']['articles'].first.keys).to match_array(@show_article_keys)
          end
        end
        context 'when folder visibility is logged_users' do
          it 'responds unauthorized' do
            get :show, params: { id: test_folder(category: test_category, visibility: :logged_users).id }, format: :json
            expect(response).to have_http_status(:unauthorized)
            expect(parse_json(response).keys).to match_array(@error_keys)
          end
        end

        context 'when folder visibility is logged_users' do
          it 'stores location and responds unauthorized' do
            folder = test_folder(category: test_category, visibility: :logged_users)
            get :show, params: { id: folder.id }, format: :html
            expect(session[:return_to]).to include("/support/solutions/folders/#{folder.id}")
            expect(response).to have_http_status(:unauthorized)
          end
        end
      end
      context 'when open_solutions is disabled' do
        before { @account.features.reload.open_solutions.destroy }
        it 'responds unauthorized' do
          get :show, params: { id: test_folder(category: test_category, visibility: :anyone).id }, format: :json
          expect(response).to have_http_status(:unauthorized)
          expect(parse_json(response).keys).to match_array(@error_keys)
        end

        context 'when folder visibility is logged_users' do
          it 'response with folder and articles' do
            get :show, params: { id: test_folder(category: test_category, visibility: :logged_users).id }, format: :json
            expect(response).to have_http_status(:unauthorized)
          end
        end
      end
    end
    context 'Multilingual Enabled' do
      before_all do
        enable_kbase_multilingual_feature
        @folder = create_folder(category_id: create_category.id)
        @article = create_article(status: 2, folder_id: @folder.id)
        @child_article = create_child_article(status: 2, folder_id: @folder.id)
      end

      context 'when folder is found' do
        context "when the user's language is not the account's primary language" do
          it 'should display translated articles with fallback to primary articles' do
            customer = create_dummy_customer
            customer.update(language: 'fr')
            log_in(customer)
            get :show, params: { id: @folder.id }, format: :json
            response_ids = parse_json(response)['folder']['articles'].map { |article| article['id'] }
            expect([@article.id, @child_article.id]).to match_array(response_ids)
            expect(response).to have_http_status(:ok)
            customer.update(language: 'en')
          end
        end

        context "when the user's language is same as the account's primary language" do
          it 'should display primary articles' do
            log_in(create_dummy_customer)
            get :show, params: { id: @folder.id }, format: :json
            response_ids = parse_json(response)['folder']['articles'].map { |article| article['id'] }
            expect([@article.id, @child_article.parent_id]).to match_array(response_ids)
            expect(response).to have_http_status(:ok)
          end
        end
      end
    end
    context 'when account is in msp mode' do
      before_all do
        @account.features.msp_plugin.create
        @account.enable_skip_portal_cname_chk!
        @category = create_category
        @folder = create_folder(category_id: @category.id)
        RSpec::Mocks.with_temporary_scope do
          allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          @portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
          @portal.save
        end
      end

      before do
        allow_any_instance_of(Support::V2::Solutions::FoldersController).to receive(:main_portal?).and_return(false)
        allow_any_instance_of(Support::V2::Solutions::FoldersController).to receive(:current_portal).and_return(@portal)
      end

      context 'when folder of category is not selected to visible in secondary portal' do
        context 'when logged in' do
          it 'should render forbidden' do
            log_in(create_dummy_customer)
            get :show, params: { id: @folder.id }, format: :json
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when logged out' do
          it 'should render unauthorized' do
            get :show, params: { id: @folder.id }, format: :json
            expect(response).to have_http_status(:unauthorized)
          end
        end
      end

      context 'when folder of category is selected to visible in secondary portal' do
        it 'should responds with folder' do
          allow_any_instance_of(Portal).to receive(:has_solution_category?).and_return(true)
          log_in(create_dummy_customer)
          get :show, params: { id: @folder.id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parse_json(response)['folder']['id']).to be @folder.id
        end
      end
    end
    context 'solution_folder_hierarchy feature' do
      before do
        allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
      end

      context 'when enabled' do
        let(:entities) { {"entities": [{ "type": 'article', "title": 'Public leaves'}, { "type": 'folder', "name": 'Leave calendar'}]} }
        let(:meta) { {"current_page": 3, "per_page": 2, "total_pages": 3, "total_entries": 5} }
        let(:folder_entities) do
          double('folder_entities',
            call: entities,
            meta: meta,
            top_scope_paginated: double('TopScope', ids: [2], to_a: []),
            bottom_scope_paginated: double('BottomScope', ids: [1], to_a: [])
          )
        end
        it 'renders folder entities with list of sub folders and articles' do
          category = create_category
          folder = create_folder(category_id: category.id)
          folder_blueprint = double('FolderBlueprint', render_as_json: nil)
          allow_any_instance_of(described_class).to(receive(:load_entities?).and_return(true))
          allow_any_instance_of(described_class).to(receive(:folder).and_return(folder))
          allow_any_instance_of(described_class).to(receive(:folder_entities).and_return(folder_entities))
          allow_any_instance_of(described_class).to(receive(:subfolder_counts).and_return({}))
          allow_any_instance_of(described_class).to(receive(:article_counts).and_return({}))
          allow_any_instance_of(Solution::Folder).to receive(:as_blueprint).with(view: :support_folders_articles_show, root: :folder, entities: folder_blueprint, meta: meta).and_return(double('Solution::Folder', as_blueprint: nil))
          allow(Solution::FolderBlueprint).to receive(:render_as_json).with(
            entities,
            view: :support_folders_entities,
            article_counts: {},
            subfolder_counts: {}
          ).and_return(folder_blueprint)
          described_class.new.send(:folder_json)
        end
      end

      context 'when not enabled ' do
        let(:meta_data) { {current_page: 1, total_pages: 3} }
        it 'renders only articles without folder entities' do
          category = create_category
          folder = create_folder(category_id: category.id)
          articles = create_article(status: 2, folder_id: folder.id)

          allow_any_instance_of(described_class).to(receive(:load_entities?).and_return(false))
          allow_any_instance_of(described_class).to receive(:folder).and_return(folder)
          allow_any_instance_of(described_class).to receive(:articles).and_return(articles)
          allow_any_instance_of(described_class).to receive(:page_meta).with(articles).and_return(meta_data)
          allow_any_instance_of(Solution::Folder).to receive(:as_blueprint).with(view: :support_show, root: :folder, articles: articles, meta: meta_data).and_return(double('Solution::Folder', as_blueprint: nil))
          expect(Solution::FolderBlueprint).to_not receive(:render_as_json)
          described_class.new.send(:folder_json)
        end
      end
    end
  end
end
