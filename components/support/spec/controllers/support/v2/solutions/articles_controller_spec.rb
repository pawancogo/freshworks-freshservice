# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::Solutions::ArticlesController do
  include SolutionsHelper
  include APIAuthHelper

  setup :activate_authlogic
  def test_category
    create_category(name: "category #{Time.now.to_i}#{rand(100000)}#{Faker::Name.name}",
                    description: "desc", is_default: false)
  end

  def test_folder(category:, visibility: :anyone)
    create_folder(name: "folder #{Time.now.to_i}#{rand(100000)}#{Faker::Name.name}",
                  description: "desc", category_id: category.id,
                  visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[visibility])
  end

  def test_article(folder:, status: :published, type: :permanent)
    create_article(title: "article #{Time.now.to_i}#{rand(100000)}#{Faker::Name.name}",
                   folder_id: folder.id, description: "new test article",
                   status: Solution::Constants::STATUS_KEYS_BY_TOKEN[status],
                   art_type: Solution::Constants::TYPE_KEYS_BY_TOKEN[type])
  end

  before_all do
    @popular_keys = %w[description external_url id title]
  end
  
  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe '#show' do
    context 'when user is logged in' do
      context 'when folder visibility set to "logged_users"' do
        context 'when article is a published article' do
          it 'responds with article successfully' do
            log_in(create_dummy_customer)
            folder = test_folder(category: test_category, visibility: :logged_users)
            article = test_article(folder: folder)
            get :show, params: { id: article.id, trace_id: 'fef054c4-a630-47b9-83b0-99374e534934' }, format: :json
            expect(response).to have_http_status(:ok)
            expect(parse_json(response)['id']).to  eql(article.id)
            expect(parse_json(response)['title']).to  eql(article.title)
            expect(parse_json(response)['description']).to eql(article.description)
          end
        end
        context 'for agent, when article is draft article' do
          it 'responds with article successfully'  do
            primary_workspace = Workspace.primary_workspace
            test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems view_tickets view_releases view_solutions publish_solutions])
            ws_info = {
              workspace_info: [
                { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
              ]
            }
            agent = add_test_esm_agent(@account, ws_info)
            log_in(agent)
            folder = test_folder(category: test_category, visibility: :agents)
            article = test_article(folder: folder, status: :draft)
            get :show, params: { id: article.id }, format: :json
            expect(response).to have_http_status(:ok)
            expect(parse_json(response)['id']).to  eql(article.id)
            expect(parse_json(response)['title']).to  eql(article.title)
            expect(parse_json(response)['description']).to eql(article.description)
          end
        end
        context 'for requestor, when article is draft article' do
          it 'responds with "forbidden" error message'  do
            log_in(create_dummy_customer)
            folder = test_folder(category: test_category, visibility: :logged_users)
            article = test_article(folder: folder, status: :draft)
            get :show, params: { id: article.id }, format: :json
            expect(response).to have_http_status(:forbidden)
          end
        end
      end
      context 'when folder is visible to agent' do
        it 'responds with article successfully' do
          log_in(add_test_agent(@account))
          folder = test_folder(category: test_category, visibility: :agents)
          article = test_article(folder: folder)
          get :show, params: { id: article.id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parse_json(response)['id']).to  eql(article.id)
          expect(parse_json(response)['title']).to  eql(article.title)
          expect(parse_json(response)['description']).to eql(article.description)
        end
      end
      context 'when folder is visible to requester' do
        it 'responds with article successfully' do
          log_in(create_dummy_customer)
          folder = test_folder(category: test_category, visibility: :logged_in)
          article = test_article(folder: folder)
          get :show, params: { id: article.id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parse_json(response)['id']).to  eql(article.id)
          expect(parse_json(response)['title']).to  eql(article.title)
          expect(parse_json(response)['description']).to eql(article.description)
        end
      end
      context 'when folder is not visible to user' do
        it 'responds with "forbidden" error message' do
          log_in(create_dummy_customer)
          folder = test_folder(category: test_category, visibility: :agents)
          article = test_article(folder: folder)
          get :show, params: { id: article.id }, format: :json
          expect(response).to have_http_status(:forbidden)
        end
      end
    end
    context 'when user is logged out' do
      context 'when open_solutions is enabled' do
        before(:each) do
          @account.features.open_solutions.create
        end
        context 'when folder visibility is "anyone"' do
          context 'when article is a published article' do
            it 'responds with article successfully' do
              folder = test_folder(category: test_category, visibility: :anyone)
              article = test_article(folder: folder)
              get :show, params: { id: article.id }, format: :json
              expect(response).to have_http_status(:ok)
              expect(parse_json(response)['id']).to  eql(article.id)
              expect(parse_json(response)['title']).to  eql(article.title)
              expect(parse_json(response)['description']).to eql(article.description)
            end
          end
          context 'for requestor, when article is draft article' do
            it 'responds with "unauthorized" error message' do
              folder = test_folder(category: test_category, visibility: :anyone)
              article = test_article(folder: folder, status: :draft)
              get :show, params: { id: article.id }, format: :json
              expect(response).to have_http_status(:unauthorized)
            end
          end
        end
        context 'when folder visibility is logged_users' do
          it 'redirect to login page with "unauthorized" error message' do
            folder = test_folder(category: test_category, visibility: :logged_users)
            article = test_article(folder: folder)
            get :show, params: { id: article.id }, format: :json
            expect(response).to have_http_status(:unauthorized)
            expect(response.body).to match('Login required')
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
        @article = test_article(folder: @folder)
        RSpec::Mocks.with_temporary_scope do
          allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
          allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
          allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
          # Portal#update_workspaces (add_default_ws_mapping) needs User.current.id for workspace_shared_settings.created_by
          stub_user = @account.users.first || @account.system_user_from_cache
          stub_user = double('User', id: 1) if stub_user.blank?
          allow(User).to receive(:current).and_return(stub_user)
          @portal = Portal.new({name: "#{Faker::Lorem.words(number: 1).join}", account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com"})
          @portal.save
        end
      end

      before(:each) do
        allow_any_instance_of(Support::V2::Solutions::ArticlesController).to receive(:main_portal?).and_return(false)
        allow_any_instance_of(Support::V2::Solutions::ArticlesController).to receive(:current_portal).and_return(@portal)
      end

      context 'when article of category is not selected to visible in secondary portal' do
        context 'when logged in' do
          it 'should render forbidden' do
            log_in(create_dummy_customer)
            get :show, params: { id: @article.id }, format: :json
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when logged out' do
          it 'should render unauthorized' do
            get :show, params: { id: @article.id }, format: :json
            expect(response).to have_http_status(:unauthorized)
          end
        end
      end

      context 'when article of category is selected to visible in secondary portal' do
        it 'should responds with article' do
          allow_any_instance_of(Portal).to receive(:has_solution_category?).and_return(true)
          log_in(create_dummy_customer)
          get :show, params: { id: @article.id }, format: :json
          expect(response).to have_http_status(:ok)
        end
      end
    end

    context 'when any special characters are given in the article title or description' do
      it 'responds with article successfully' do
        log_in(create_dummy_customer)
        folder = test_folder(category: test_category, visibility: :logged_users)
        article = create_article(title: 'hello    ..>', description: 'description with < and > and space   ..', status: 2, folder_id: folder.id, art_type: 1, source: 1)
        get :show, params: { id: article.id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parse_json(response)['id']).to  eql(article.id)
        expect(parse_json(response)['title']).to  eql(article.title)
        expect(parse_json(response)['description']).to eql(article.description)
      end
    end
  end

  describe '#popular' do
    it 'lists the popular articles' do
      @category = create_category
      folder = test_folder(category: test_category, visibility: :logged_users)
      test_article(folder: folder)
      log_in(create_dummy_customer)
      get :popular, format: :json
      expect(response).to have_http_status(:ok)
      expect(parse_json(response).first.keys).to match_array(@popular_keys)
    end

    describe '#pagination support' do
      it 'supports pagination' do
        log_in(create_dummy_customer)
        folder = test_folder(category: test_category, visibility: :logged_users)
        5.times { test_article(folder: folder) }
        get :popular, format: :json, params: { per_page: 2, page: 1 }
        expect(response).to have_http_status(:ok)
        expect(parse_json(response).size).to eq(2)
      end
      it "supports a maximum per page of #{Support::V2::Solutions::ArticlesController::PER_PAGE}" do
        log_in(create_dummy_customer)
        folder = test_folder(category: test_category, visibility: :logged_users)
        11.times { test_article(folder: folder) }
        get :popular, format: :json, params: { per_page: 11, page: 1 }
        expect(response).to have_http_status(:ok)
        expect(parse_json(response).size).to be <= described_class::PER_PAGE
      end
      context 'when page params are not passed' do
        it "provides a default per_page of #{described_class::DEFAULT_PER_PAGE}" do
          log_in(create_dummy_customer)
          folder = test_folder(category: test_category, visibility: :logged_users)
          5.times { test_article(folder: folder) }
          get :popular, format: :json
          expect(response).to have_http_status(:ok)
          expect(parse_json(response).size).to eq(described_class::DEFAULT_PER_PAGE)
        end
      end
    end
  end
end
