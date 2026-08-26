# frozen_string_literal: true
require 'spec_helper'

module Catalog
  RSpec.describe ApiItemsController, type: :controller, v2_controller: true do
    include Catalog::ItemHelper
    include Catalog::ApiItemsTestHelper
    include JsonPattern
    include WorkspaceHelper
    include WorkspacesHelper
    include UsersHelper
    include ClientHelper

    before { setup }

    def wrap_cname(params)
      { api_item: params }
    end
    let(:workspace_id) { Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

    context '#ApiItemsController' do
      before_all do
        @primary_workspace = Account.current.workspaces.find_by(primary: true)
        @category = create_service_category(workspace_id: primary_workspace.display_id)
        @sr_item = create_service_item(@category.id, workspace_id: @category.workspace_id)
      end

      it 'show an item' do
        get :show, params: construct_params(id: @sr_item.id)[:params]
        assert_response 200
      end

      it 'should return 403 if current user does not have access to a catalog item' do
        catalog_item_req = Catalog::ApiItemsController.new
        user_obj = double('user')
        user_workspace_ids = [@sr_item.workspace_id + 1 ]
        catalog_item_req.instance_variable_set(:@item, @sr_item)
        allow(catalog_item_req).to receive(:current_user).and_return(user_obj)
        allow(user_obj).to receive(:user_workspace_ids).and_return(user_workspace_ids)
        expect(catalog_item_req).to receive(:access_denied)
        catalog_item_req.send(:validate_item_access)
      end

    end

    describe '#index' do
      context 'with workspace applicability' do
        context 'when account mode is MSP', account_mode: :msp do
          let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
          let(:workspace) { create_client }
          let!(:item_with_specific_client) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id]) } }
          let!(:item_with_all_clients) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) } }
          let!(:item_with_none) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: []) } }

          context 'when applicable to workspace is all clients' do
            let(:params) { { applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }
            it 'should fetch items applicable to all clients', testID: %w(61770742) do
              get :index, params: controller_params(params)[:params]
              expect(response).to have_http_status(:ok)
              expected_response = parsed_response['service_items'].map { |si| si['name'] }
              (item_with_all_clients + item_with_specific_client + item_with_none).each do |item|
                expect(expected_response).to include(item.name)
              end
            end
          end

          context 'when applicable to workspace is specific client' do
            let(:params) { { applicable_to_workspace_id: workspace.display_id } }
            it 'should fetch items applicable to specific client', testID: %w(61770756) do
              get :index, params: controller_params(params)[:params]
              expect(response).to have_http_status(:ok)
              expected_response = parsed_response['service_items'].map { |si| si['name'] }
              (item_with_specific_client + item_with_all_clients).each do |item|
                expect(expected_response).to include(item.name)
              end
              expect(expected_response).not_to include(item_with_none.first.name)
            end
          end

          context 'when applicable to workspace is none' do
            let(:params) { { applicable_to_workspace_id: -1 } }
            it 'should fetch items applicable to none', testID: %w(61770741) do
              get :index, params: controller_params(params)[:params]
              expect(response).to have_http_status(:ok)
              expected_response = parsed_response['service_items'].map { |si| si['name'] }
              expect(expected_response).to include(item_with_none.first.name)
              (item_with_specific_client + item_with_all_clients).each do |item|
                expect(expected_response).not_to include(item.name)
              end
            end
          end
        end

        context 'when account mode is ITSM' do
          context 'when applicable to workspace params is passed' do
            let(:params) { { applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }
            it 'should throw bad request' do
              get :index, params: controller_params(params)[:params]
              expect(response).to have_http_status(:bad_request)
              match_json([bad_request_error_pattern('applicable_to_workspace_id', :invalid_field)])
            end
          end
        end
      end
    end

    before_all do
      @workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      @category = create_service_category(workspace_id: @workspace_id)
      (1..10).each { |_x| create_service_item(@category.id) }
      @customer = create_dummy_customer
      @test_agent = add_test_agent
      @search_keys = %w[service_items meta]
      @search_meta_keys = %w[total_items total_pages current_page]
    end
    it "catalog items by category" do
      get(:index, controller_params(category_id: @category.id))
      assert_response(200)
      expect((JSON.parse(response.body)["service_items"].count == 10)).to be_truthy
    end
    it "catalog category invalid" do
      get(:index, controller_params(category_id: 99999))
      assert_response(400)
    end
    def wrap_cname(params)
      { api_item: params }
    end
    it "index with link header" do
      get(:index, controller_params(per_page: 9, category_id: @category.id))
      assert_response(200)
      expect((JSON.parse(response.body)["service_items"].count == 9)).to be_truthy
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/service_catalog/items?category_id=#{@category.id}&per_page=9&page=2>; rel=\"next\""))
      get(:index, controller_params(per_page: 9, page: 2))
      assert_response(200)
      expect((JSON.parse(response.body)["service_items"].count == 1)).to be_falsey
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/service_catalog/items?page=3&per_page=9>; rel=\"next\""))
    end
    it 'should return items for primary workspace' do
      get :index, params: controller_params(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params]
      expect(response).to have_http_status(:ok)
      response_item_names = JSON.parse(response.body)['service_items'].map { |item| item['name'] }
      ws_item_names = Workspace.current.catalog_items.map(&:name)
      expect(response_item_names.size).to eq(30)
      response_item_names.each do |item_name|
        expect(ws_item_names).to include(item_name)
      end
    end
    it "show item" do
      item = @account.catalog_items.first
      get(:show, controller_params(id: item.id))
      assert_response(200)
      match_json(item_pattern(item))
    end
    it "handle show request for missing item" do
      get(:show, construct_params(id: 9999))
      assert_response(404)
    end
    it "handle show request for invalid item id" do
      get(:show, construct_params(id: Faker::Lorem.words(number: 2).join))
      assert_response(404)
    end
    it "search service items without service catalog feature" do
      Account.current.features.service_catalog.destroy
      params = { search_term: "adobe" }
      get(:search, controller_params(params))
      assert_response(403)
      match_json(request_error_pattern(:require_feature, feature: "Service Catalog"))
      Account.current.features.service_catalog.create
    end
    it "search service items" do
      params = { search_term: "adobe" }
      get(:search, controller_params(params))
      assert_response(200)
      expect(@search_keys).to(eq(JSON.parse(response.body).keys))
      expect(@search_meta_keys).to(eq(JSON.parse(response.body)["meta"].keys))
    end
    it "search service items with valid email" do
      params = { search_term: "adobe", user_email: @customer.email }
      get(:search, controller_params(params))
      assert_response(200)
      expect(@search_keys).to(eq(JSON.parse(response.body).keys))
      expect(@search_meta_keys).to(eq(JSON.parse(response.body)["meta"].keys))
    end
    it "search service items with invalid email" do
      params = { search_term: "adobe", user_email: "abcd" }
      get(:search, controller_params(params))
      assert_response(422)
      match_json(request_error_pattern(:email_not_found))
    end
    it "search service items with user cannot assume identity" do
      params = { search_term: 'adobe', user_email: @test_agent.email }
      get(:search, controller_params(params))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end
    it "search service items with page and per page" do
      params = { search_term: "adobe", user_email: @customer.email, page: 2, per_page: 1 }
      get(:search, controller_params(params))
      assert_response(200)
      expect(@search_keys).to(eq(JSON.parse(response.body).keys))
      expect(@search_meta_keys).to(eq(JSON.parse(response.body)["meta"].keys))
      expect(params[:per_page].to_i).to(eq(JSON.parse(response.body)["service_items"].count))
      expect(params[:page].to_i).to(eq(JSON.parse(response.body)["meta"]["current_page"].to_i))
    end

    context 'when account is MSP', account_mode: :msp do
      let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:client) { create_client }
      let(:category) { create_service_category(workspace_id: workspace_id) }
      let(:another_category) { create_service_category(workspace_id: workspace_id) }
      let(:expected_service_items) { Account.current.catalog_items.active.includes(:additional_items, :visible_fields, client_applicability: :applicable_to_workspaces) }
      before_all do
        @workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      describe '#index' do
        it 'returns the service items' do
          get :index, params: controller_params[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items'].size).to eq(expected_service_items.size)
        end

        context 'when category id is passed' do
          let!(:service_items) { Array.new(2) { create_service_item(category.id, workspace_id: workspace_id) } }
          let!(:other_service_items) { Array.new(2) { create_service_item(another_category.id, workspace_id: workspace_id) } }

          it 'returns the service items' do
            get :index, params: controller_params(category_id: category.id)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['service_items'].size).to eq(service_items.size)
            expect(parsed_response['service_items'].map { |item| item['id'] }).to include(*service_items.map(&:id))
            expect(parsed_response['service_items'].map { |item| item['id'] }).not_to include(*other_service_items.map(&:id))
          end

          context 'when applicable to workspace id is passed' do
            let!(:other_category_service_items) { Array.new(2) { create_service_item(another_category.id, workspace_id: workspace_id) } }
            let!(:service_items) { Array.new(2) { create_service_item(category.id, workspace_id: workspace_id, applicable_to_workspace_ids: [client.display_id]) } }

            it 'returns the service items' do
              get :index, params: controller_params(category_id: category.id, applicable_to_workspace_id: client.display_id)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items'].size).to eq(service_items.size)
              expect(parsed_response['service_items'].map { |item| item['id'] }).to include(*service_items.map(&:id))
              expect(parsed_response['service_items'].map { |item| item['id'] }).not_to include(other_category_service_items.map(&:id))
            end
          end

          context 'when category id is invalid' do
            it 'returns an error' do
              get :index, params: controller_params(category_id: Faker::Number.number(digits: 10))[:params]
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('category_id', 'Invalid category')])
            end
          end
        end

        context 'when applicable to workspace id is passed' do
          let(:client) { create_client }
          let!(:other_category_service_items) { Array.new(2) { create_service_item(another_category.id, workspace_id: workspace_id, applicable_to_workspace_ids: [client.display_id]) } }
          let!(:service_items) { Array.new(2) { create_service_item(category.id, workspace_id: workspace_id, applicable_to_workspace_ids: [client.display_id]) } }
          let!(:global_service_items) { Array.new(2) { create_service_item(category.id, workspace_id: workspace_id, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) } }

          it 'returns the service items' do
            get :index, params: controller_params(applicable_to_workspace_id: client.display_id)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['service_items'].size).to eq(service_items.size + other_category_service_items.size + global_service_items.size)
            expect(parsed_response['service_items'].map { |item| item['id'] }).to include(*service_items.map(&:id), *other_category_service_items.map(&:id), *global_service_items.map(&:id))
          end

          skip context 'when applicable to workspace id is -1' do
            let(:applicable_to_none_service_items) { Array.new(2) { create_service_item(category.id, workspace_id: workspace_id, applicable_to_workspace_ids: []) } }

            it 'returns the service items' do
              get :index, params: controller_params(applicable_to_workspace_id: -1)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['service_items'].size).to eq(applicable_to_none_service_items.size)
              expect(parsed_response['service_items'].map { |item| item['id'] }).to include(*applicable_to_none_service_items.map(&:id))
              expect(parsed_response['service_items'].map { |item| item['id'] }).not_to include(*service_items.map(&:id))
              expect(parsed_response['service_items'].map { |item| item['id'] }).not_to include(*other_category_service_items.map(&:id))
              expect(parsed_response['service_items'].map { |item| item['id'] }).not_to include(*global_service_items.map(&:id))
            end
          end
        end

        context 'when applicable to workspace id is invalid' do
          let(:invalid_workspace_id) { Faker::Number.number(digits: 10) }

          it 'returns an error' do
            get :index, params: controller_params(applicable_to_workspace_id: invalid_workspace_id)[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(:applicable_to_workspace_id, :invalid_client_id, invalid_client_ids: invalid_workspace_id, code: :invalid_workspace_id)])
          end
        end
      end

      describe '#show' do
        let(:service_item) { create_service_item(category.id, workspace_id: workspace_id, applicable_to_workspace_ids: [client.display_id]) }

        it 'returns the service item' do
          get :show, params: controller_params(id: service_item.display_id)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_item']['id']).to eq(service_item.id)
        end

        context 'when item is not found' do
          it 'returns an error' do
            get :show, params: controller_params(id: Faker::Number.number(digits: 10))[:params]
            expect(response).to have_http_status(:not_found)
          end
        end
      end

      context '#search' do
        let(:service_item) { create_service_item(category.id, workspace_id: workspace_id, applicable_to_workspace_ids: [client.display_id]) }

        it 'returns the service item' do
          get :search, params: controller_params(search_term: service_item.name)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['service_items'].size).to eq(1)
        end

        context 'when invalid email is passed' do
          it 'returns an error' do
            get :search, params: controller_params(search_term: service_item.name, user_email: Faker::Internet.email)[:params]
            expect(response).to have_http_status(:unprocessable_entity)
            expect(parsed_response).to match_json_expression(request_error_pattern(:email_not_found))
          end
        end
      end
    end
  end
end
