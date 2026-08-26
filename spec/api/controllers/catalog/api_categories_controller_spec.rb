# frozen_string_literal: true
require 'spec_helper'

module Catalog
  RSpec.describe ApiCategoriesController, type: :controller, v2_controller: true do
    include ::Catalog::ItemHelper
    include ::Catalog::ApiItemsTestHelper
    include ::ControllerTestHelper
    include ::WorkspaceHelper

    before do
      setup
      @category = create_service_category(workspace_id: workspace_id)
    end
    let(:workspace_id) { Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

    context '#ApiCategoriesController' do

      it 'should show the category in public API' do
        stub_public_api
        test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace(false)
        category = create_service_category(workspace_id: test_workspace.display_id)
        get :show, params: controller_params({ id: category.id })[:params]
        assert_response 200
      ensure
        stub_public_api
      end
    end

    def wrap_cname(params)
      { api_categories: params }
    end

    it 'catalog category index with hierarchy enabled' do
      allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      categories = @account.catalog_categories
      result = Catalog::CategoryBlueprint.render_as_hash(
        categories,
        view: :public_api,
        root: :service_categories
      )
      expect(result).to have_key(:service_categories)
    end
    it "pagination catalog category index" do
      count = 2
      get(:index, controller_params(page: 2, per_page: count))
      assert_response(200)
      categories_response = JSON.parse(response.body)["service_categories"]
      expect(count).to(eq(categories_response.length))
    end
    it "valid get service category" do
      put(:show, controller_params(id: @category.id))
      assert_response(200)
      json_body = JSON.parse(response.body)
      expect((json_body["service_category"]["name"] == @category.name)).to be_truthy
      expect((json_body["service_category"]["description"] == @category.description)).to be_truthy
    end
    it "valid create service category" do
      scname = Faker::Company.name
      post(:create, construct_params(name: scname, description: "TestDesc"))
      assert_response(200)
      json_body = JSON.parse(response.body)
      expect(json_body["service_category"]).to be_truthy
      expect((json_body["service_category"]["name"] == scname)).to be_truthy
    end
    it "empty create service category" do
      post(:create, construct_params(name: "", description: "TestDesc"))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect((json_body["description"] == "Validation failed")).to be_truthy
      expect((json_body["errors"][0]["code"] == "invalid_value")).to be_truthy
      expect((json_body["errors"][0]["message"] == "It should not be blank as this is a mandatory field")).to be_truthy
    end
    it "duplicate create service category" do
      scname = Faker::Company.name
      post(:create, construct_params(name: scname, description: "TestDesc"))
      post(:create, construct_params(name: scname, description: "TestDesc2"))
      assert_response(409)
      json_body = JSON.parse(response.body)
      expect((json_body["description"] == "Validation failed")).to be_truthy
      expect((json_body["errors"][0]["field"] == "name")).to be_truthy
      expect((json_body["errors"][0]["code"] == "duplicate_value")).to be_truthy
      expect((json_body["errors"][0]["message"] == "It should be a unique value")).to be_truthy
    end
    it "valid update service category" do
      scname = Faker::Company.name
      scdesc = "Test description"
      params_hash = { id: @category.id, name: scname, description: scdesc }
      put(:update, construct_params(params_hash))
      assert_response(200)
      json_body = JSON.parse(response.body)
      expect((json_body["service_category"]["name"] == scname)).to be_truthy
      expect((json_body["service_category"]["description"] == scdesc)).to be_truthy
    end
    it "empty update service category" do
      scdesc = "Test description"
      params_hash = { id: @category.id, name: "", description: scdesc }
      put(:update, construct_params(params_hash))
      assert_response(400)
      json_body = JSON.parse(response.body)
      expect((json_body["description"] == "Validation failed")).to be_truthy
      expect((json_body["errors"][0]["field"] == "name")).to be_truthy
      expect((json_body["errors"][0]["code"] == "invalid_value")).to be_truthy
      expect((json_body["errors"][0]["message"] == "It should not be blank as this is a mandatory field")).to be_truthy
    end
    it "delete service category" do
      delete(:destroy, construct_params(id: @category.id))
      assert_response(204)
    end

    it 'should return 400 status response instead of 500 when sending update params as empty' do
      put :update, params: { id: @category.id }, format: :json
      expect(response.status).to eq(400)
    end

    context 'when account is MSP', account_mode: :msp do
      let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

      describe '#index' do
        let(:expected_categories) { @account.catalog_categories }

        it 'returns the categories' do
          get :index, params: controller_params[:params]
          expect(response).to have_http_status(:ok)
          parsed_response['service_categories'].each do |category|
            expected_category = expected_categories.find { |c| c.id == category['id'] }
            expect(category).to match_json_expression(category_pattern(expected_category))
          end
        end

        context 'when valid workspace_id is provided' do
          it 'returns the categories' do
            get :index, params: controller_params(workspace_id: workspace_id)[:params]
            expect(response).to have_http_status(:ok)
            parsed_response['service_categories'].each do |category|
              expected_category = expected_categories.find { |c| c.id == category['id'] }
              expect(category).to match_json_expression(category_pattern(expected_category))
            end
          end
        end

        context 'when invalid workspace_id is provided' do
          let(:workspace_id) { Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

          it 'returns the categories' do
            get :index, params: controller_params(workspace_id: workspace_id)[:params]
            expect(response).to have_http_status(:ok)
            parsed_response['service_categories'].each do |category|
              expected_category = expected_categories.find { |c| c.id == category['id'] }
              expect(category).to match_json_expression(category_pattern(expected_category))
            end
          end
        end
      end
    end
  end
end
