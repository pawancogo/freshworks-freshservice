require_relative '../../spec_helper'
require_relative 'shared_examples_products_controller_spec.rb'

module Cmdb
  RSpec.describe ApiProductsController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    include(Cmdb::ApiProductsTestHelper)
    include(JsonPattern)
    include Cmdb::VendorHelper
    include Cmdb::ProductHelper
    include ControllerTestHelper
    before do
      setup
      common_setup
    end
    @@before_all_run = false
    def common_setup
      return if @@before_all_run
      Account.current.itil_products.delete_all
      Account.current.itil_vendors.delete_all
      Account.current.purchase_orders.delete_all
      5.times { create_itil_product }
      @@before_all_run = true
    end
    include_examples 'product index action'
    it('index with filter param page as non number shall return bad request') do
      page = 'abc'
      get(:index, controller_params(page: page))
      assert_response(400)
      match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value)])
    end
    it('index with filter param page as negative number shall return bad request') do
      page = -1
      get(:index, controller_params(page: page))
      assert_response(400)
      match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value)])
    end
    it('index with filter param per_page as non number shall return bad request') do
      per_page = 'abc'
      get(:index, controller_params(per_page: per_page))
      assert_response(400)
      match_json([bad_request_error_pattern('per_page', 'It should be a Positive Integer less than or equal to 100', code: :invalid_value)])
    end
    it('index with filter param per_page as negative number shall return bad request') do
      per_page = -1
      get(:index, controller_params(per_page: per_page))
      assert_response(400)
      match_json([bad_request_error_pattern('per_page', 'It should be a Positive Integer less than or equal to 100', code: :invalid_value)])
    end
    it('index with filter param per_page exceeds max supportable number shall return bad request') do
      per_page = 101
      get(:index, controller_params(per_page: per_page))
      assert_response(400)
      match_json([bad_request_error_pattern('per_page', :per_page_invalid, max_value: 100, code: :invalid_value)])
    end
    it('index without filter params page and per_page shall return success response') do
      get(:index, controller_params({}))
      assert_response(200)
    end
    it("index with link header") do
      per_page = (Account.current.itil_products.count - 1)
      get(:index, controller_params(:per_page => per_page))
      assert_response(200)
      expect((JSON.parse(response.body)["products"].count == per_page)).to(be_truthy)
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/products?per_page=#{per_page}&page=2>; rel=\"next\""))
      get(:index, controller_params(:per_page => per_page, :page => 2))
      assert_response(200)
      expect((JSON.parse(response.body)["products"].count == 1)).to(be_truthy)
      expect(response.headers["Link"]).to(be_nil)
    end

    it("show product") do
      product = Account.current.itil_products.first
      get(:show, construct_params(:id => product.id))
      assert_response(200)
      match_json(product_pattern(product))
    end
    it("handle show request for missing product") do
      get(:show, construct_params(:id => 2000))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it("handle show request for invalid product id") do
      get(:show, construct_params(:id => Faker::Lorem.words(number: 2).join))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it('show public api request shall not populate vendors') do
      product = create_itil_product
      get(:show, construct_params(id: product.id, include: 'vendors'))
      assert_response(200)
      match_json(product_pattern(product))
      product_response = JSON.parse(response.body)['product']
      expect((product_response['vendors'].present?)).to(be_falsey)
    end
    it('show private api request shall not populate vendors when query param include is not passed') do
      product = create_itil_product
      create_itil_vendor(product.id)
      stub_private_api
      get(:show, controller_params(id: product.id, version: 'private'))
      assert_response(200)
      product_response = JSON.parse(response.body)['product']
      expect((product_response['vendors'].present?)).to(be_falsey)
    end
    it('show private api request shall throw error when query param include is not supported value') do
      product = create_itil_product
      create_itil_vendor(product.id)
      stub_private_api
      get(:show, controller_params(id: product.id, include: 'WRONG_VALUE', version: 'private'))
      assert_response(400)
    end
    it('show private api request shall populate vendors') do
      product = create_itil_product
      create_itil_vendor(product.id)
      stub_private_api
      get(:show, controller_params(id: product.id, include: 'vendors', version: 'private'))
      assert_response(200)
      product_response = JSON.parse(response.body)['product']
      expect((product_response['vendors'].present?)).to(be_truthy)
      expect((product_response['vendors'].count)).to eq(1)
    end
    it('show private api request shall populate vendors and shall not exceed max limit') do
      stub_const('Cmdb::ProductConstants::MAX_PRODUCT_VENDORS', 2)
      product = create_itil_product
      create_itil_vendor(product.id)
      create_itil_vendor(product.id)
      create_itil_vendor(product.id)
      stub_private_api
      get(:show, controller_params(id: product.id, include: 'vendors', version: 'private'))
      assert_response(200)
      product_response = JSON.parse(response.body)['product']
      expect((product_response['vendors'].present?)).to(be_truthy)
      expect((product_response['vendors'].count)).to eq(2)
    end

    include_examples 'product create action'

    it("create with no mandatory field") do
      hardware = @account.ci_types.hardware
      post(:create, construct_params(:asset_type_id => hardware.id))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :missing_field)])
    end
    it("create with empty name field") do
      hardware = @account.ci_types.hardware
      post(:create, construct_params(:name => "", :asset_type_id => hardware.id))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :blank, :code => :invalid_value)])
    end
    it("create with empty asset type id field") do
      product_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = nil
      post(:create, construct_params(:name => product_name, :asset_type_id => asset_type_id))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", asset_type_id, :prepend_msg => "It should not be blank as this is a mandatory field", :code => :invalid_value)])
    end
    it("create with invalid asset type id") do
      product_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = (@account.ci_types.maximum(:id) + 100)
      post(:create, construct_params(:name => product_name, :asset_type_id => asset_type_id))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", asset_type_id, :prepend_msg => "There is no valid asset type which corresponds to this ID: ", :code => :invalid_value)])
    end
    it("create with other asset type id") do
      product_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = @account.ci_types.find_by(:ref_id => Cmdb::CmdbConstants::CI_TYPES[:others]).id
      post(:create, construct_params(:name => product_name, :asset_type_id => asset_type_id))
      assert_response(400)
      match_json([bad_request_error_pattern("asset_type_id", asset_type_id, :prepend_msg => "The asset type which corresponds to this ID: ", :append_msg => ", is neither hardware nor consumable", :code => :invalid_value)])
    end
    it("create with name more than 255 chars") do
      hardware = @account.ci_types.hardware
      post(:create, construct_params(:name => ("a" * 260), :asset_type_id => hardware.id))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :too_long_too_short, :current_count => 260, :element_type => "characters", :max_count => 255, :min_count => 1)])
    end
    it("create with invalid status") do
      product_name = "#{Faker::Lorem.words(number: 1).join}"
      hardware = @account.ci_types.hardware
      post(:create, construct_params(:name => product_name, :asset_type_id => hardware.id, :status => "retired"))
      assert_response(400)
      match_json([bad_request_error_pattern("status", nil, :prepend_msg => "It should be one of these values: '[\"In Production\", 1],[\"In Pipeline\", 2],[\"Retired\", 3]'", :code => :invalid_value)])
    end
    it("create with invalid acq mode") do
      product_name = "#{Faker::Lorem.words(number: 1).join}"
      hardware = @account.ci_types.hardware
      post(:create, construct_params(:name => product_name, :asset_type_id => hardware.id, :mode_of_procurement => "buy"))
      assert_response(400)
      match_json([bad_request_error_pattern("mode_of_procurement", nil, :prepend_msg => "It should be one of these values: '[\"Buy\", 1],[\"Lease\", 2],[\"Both\", 3]'", :code => :invalid_value)])
    end
    it("create with invalid description") do
      product_name = "#{Faker::Lorem.words(number: 1).join}"
      hardware = @account.ci_types.hardware
      post(:create, construct_params(:name => product_name, :asset_type_id => hardware.id, :description => -1))
      assert_response(400)
      match_json([bad_request_error_pattern("description", nil, :prepend_msg => "The value provided is of type Integer.It should be of type String", :code => :duplicate_value)])
    end
    it("create with invalid depreciation") do
      product_name = "#{Faker::Lorem.words(number: 1).join}"
      asset_type_id = @account.ci_types.hardware.id
      depreciation = (@account.cmdb_depreciations.maximum(:id) + 100)
      post(:create, construct_params(:name => product_name, :asset_type_id => asset_type_id, :depreciation_type_id => depreciation))
      assert_response(400)
      match_json([bad_request_error_pattern("depreciation_type_id", depreciation, :prepend_msg => "There is no depreciation which corresponds to this ID: ", :code => :invalid_value)])
    end
    it("name update for product") do
      product = create_itil_product
      params = { :id => product.id, :name => Faker::Lorem.words(number: 2).join }
      put(:update, construct_params(params))
      updated_product = Account.current.itil_products.find_by(:id => product.id)
      (updated_product.name == params[:name])
      match_json(product_pattern(updated_product))
      assert_response(200)
    end
    it("update name with empty string for product") do
      product = create_itil_product
      params = { :id => product.id, :name => "" }
      put(:update, construct_params(params))
      assert_response(400)
    end
    it("update name with integer for product") do
      product = create_itil_product
      params = { :id => product.id, :name => -1 }
      put(:update, construct_params(params))
      assert_response(400)
    end
    it("update asset type id with invalid value for product") do
      product = create_itil_product
      params = { :id => product.id, :asset_type_id => Faker::Lorem.words(number: 2).join }
      put(:update, construct_params(params))
      assert_response(400)
    end

    include_examples 'product update action'

    it("update description with invalid html for product") do
      product = create_itil_product
      params = { :id => product.id, :description => "<div>Hi<" }
      put(:update, construct_params(params))
      assert_response(200)
    end
    it("update description with empty string for product") do
      product = create_itil_product
      params = { :id => product.id, :description => "" }
      put(:update, construct_params(params))
      assert_response(200)
    end
    it("update description with double quoted string as value for product") do
      product = create_itil_product
      params = { :id => product.id, :description => "" }
      put(:update, construct_params(params))
      assert_response(200)
    end
    it("destroy") do
      product = create_itil_product
      delete(:destroy, construct_params(:id => product.id))
      assert_response(204)
      expect(Account.current.itil_products.find_by(:id => product.id).nil?).to(eq(true))
    end
    it("destroy with invalid id") do
      delete(:destroy, construct_params(:id => 2000))
      assert_response(404)
    end
    it("destroy product with associated assets") do
      product = Account.current.itil_products.first
      asset = itil_create_product_asset(:id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id)
      delete(:destroy, construct_params(:id => product.id))
      assert_response(400)
      match_json([bad_request_error_pattern("base", :product_associated_with_assets, :product => product.name)])
    end
    it("destroy should update purchase order items") do
      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!
      @account.add_features(["purchase_order"])
      product = create_itil_product
      vendor = FactoryBot.build(:itil_vendor)
      vendor.save
      po = Pom::PurchaseOrder.new(:name => "po_name", :po_number => "PO-123", :vendor_id => vendor.id, :vendor_details => "vendor details", :shipping_address => "abc", :billing_same_as_shipping => true, :currency_code => "USD", :account_id => @account.id, :status_id => 20, :items_attributes => ([{ :name => product.name, :item_type_id => 1, :item_id => product.id, :description => product.name, :cost => 77.3, :ordered => 2, :tax => 10.5 }]))
      po.user_id = 1
      po.save!
      expect(po.items.first.item_type_id).to(eq(1))
      delete(:destroy, construct_params(:id => product.id))
      assert_response(204)
      po.reload
      expect(po.items.first.item_type_id).to(eq(3))
      @account.remove_features(["purchase_order"])
    ensure
      po_form.destroy!
    end
    it("search with missing search term") do
      controller.instance_variable_set(:@private_api, true)
      get(:search, controller_params)
      assert_response(400)
      match_json([bad_request_error_pattern("q", :missing_field)])
    end
    it("search with invalid params") do
      controller.instance_variable_set(:@private_api, true)
      get(:search, controller_params(:invalid_param => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
    end
    it("search with empty search term") do
      controller.instance_variable_set(:@private_api, true)
      get(:search, controller_params(:q => ""))
      assert_response(400)
      match_json([bad_request_error_pattern("q", "", :code => :invalid_value, :prepend_msg => "It should not be blank as this is a mandatory field")])
    end
    it("search with search term exceeding char limit") do
      controller.instance_variable_set(:@private_api, true)
      get(:search, controller_params(:q => ("a" * 256)))
      assert_response(400)
      match_json([bad_request_error_pattern("q", :too_long_too_short, :element_type => "characters", :current_count => 256, :min_count => 1, :max_count => (ApiConstants::MAX_LENGTH_STRING))])
    end
    it("search for pagination") do
      controller.instance_variable_set(:@private_api, true)
      products_arr = []
      2.times { (products_arr << create_itil_product) }
      search_term = products_arr[0].name
      products_arr[1].update_attribute(:name, (search_term + "_#{Time.now.to_i}"))
      per_page = 1
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:new) do |arg|
        expect(arg.params.size).to(eq(1))
      end
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Itil::Product.where(['name LIKE (?) ', "#{search_term}%"]).limit(per_page)))
      get(:search, controller_params(:q => search_term, :per_page => per_page))
      expect((JSON.parse(response.body)["products"].count == per_page)).to(be_truthy)
      assert_response(200)
    end
    it 'should create product with created_at' do
      created_at = 2.days.ago.to_datetime
      request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
      product_name = "#{Faker::Lorem.words(number: 1).join}"
      hardware = @account.ci_types.hardware
      post(:create, construct_params(name: product_name, created_at: created_at, asset_type_id: hardware.id))
      assert_response(201)
      product = Account.current.itil_products.reload.find_by(name: product_name)
      expect(product.created_at.to_i).to eq(created_at.to_i)
    end
    it 'should not create product with created_at' do
      created_at = 2.days.ago.to_datetime
      product_name = "#{Faker::Lorem.words(number: 1).join}"
      hardware = @account.ci_types.hardware
      post(:create, construct_params(name: product_name, created_at: created_at, asset_type_id: hardware.id))
      assert_response(400)
      match_json([bad_request_error_pattern('created_at', 'invalid_field', {code: :invalid_field})])
    end

    describe 'list' do
      it 'returns products list with default pagination' do
        get(:list, controller_params({}))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        expect(products).to be_an(Array)
        expect(products.length).to be <= ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
      end

      it 'filters products by ci_type_id' do
        computer = @account.ci_types.computer
        product = create_itil_product(ci_type_id: computer.id, status: 2)
        get(:list, controller_params(ci_type_id: Cmdb::CiType.hardware.id))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        expect(products.map { |p| p['id'] }).to include(product.id)
      end

      it 'excludes products by vendor id' do
        product = create_itil_product(status: 2)
        vendor = create_itil_vendor(product.id)
        other_product = create_itil_product(status: 2)
        get(:list, controller_params(exclude_vendor: vendor.id))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        product_ids = products.map { |p| p['id'] }
        expect(product_ids).not_to include(product.id)
        expect(product_ids).to include(other_product.id)
      end

      it 'searches products by name' do
        # Partial query must not match other rows; Lorem.word[0..3] collides once many products exist (common_setup only clears once).
        token = SecureRandom.hex(8)
        unique_name = "#{token}_item"
        product = create_itil_product(name: unique_name, status: 2)
        get(:list, controller_params(q: token[0..3]))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        expect(products.length).to eq(1)
        expect(products.first['id']).to eq(product.id)
      end

      it 'paginates results' do
        3.times { create_itil_product(status: 2) }
        per_page = 2
        get(:list, controller_params(per_page: per_page))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        expect(products.length).to eq(per_page)
      end

      it 'filters products by item_type loaner' do
        hardware = @account.ci_types.hardware
        product = create_itil_product(ci_type_id: hardware.id, status: 2)
        get(:list, controller_params(item_type: Cmdb::ProductConstants::ITEM_TYPE[:loaner]))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        product_ids = products.map { |p| p['id'] }
        expect(product_ids).to include(product.id)
      end

      it 'filters products by item_type with ci_type_id' do
        hardware = @account.ci_types.hardware
        product = create_itil_product(ci_type_id: hardware.id, status: 2)
        get(:list, controller_params(item_type: Cmdb::ProductConstants::ITEM_TYPE[:permanent], ci_type_id: hardware.id))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        product_ids = products.map { |p| p['id'] }
        expect(product_ids).to include(product.id)
      end

      it 'filters products by ci_type_id without item_type' do
        consumable_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
        product = create_itil_product(ci_type_id: consumable_type.id, category_id: consumable_type.root_id, status: 2)
        get(:list, controller_params(ci_type_id: consumable_type.id))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        product_ids = products.map { |p| p['id'] }
        expect(product_ids).to include(product.id)
      end

      it 'filters products by item_type loaner and returns hardware subtree products' do
        hardware = @account.ci_types.hardware
        hardware_subtype = @account.ci_types.where(parent_ci_type: hardware.id).first
        product = create_itil_product(ci_type_id: hardware_subtype.id, status: 2)
        get(:list, controller_params(item_type: Cmdb::ProductConstants::ITEM_TYPE[:loaner]))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        product_ids = products.map { |p| p['id'] }
        expect(product_ids).to include(product.id)
      end

      it 'handles item_type non-loaner with nil values' do
        hardware = @account.ci_types.hardware
        product = create_itil_product(ci_type_id: hardware.id, status: 2)
        get(:list, controller_params(item_type: Cmdb::ProductConstants::ITEM_TYPE[:permanent]))
        assert_response(200)
        products = JSON.parse(response.body)['products']
        product_ids = products.map { |p| p['id'] }
        expect(product_ids).to include(product.id)
      end

      it 'finds ci_type from cache and filters by category_id when ci_type is present' do
        ci_type = @account.ci_types.computer
        product = create_itil_product(ci_type_id: ci_type.id, category_id: ci_type.root_id, status: 2)
        allow(Cmdb::CiType).to receive(:find_from_cache).with({id: ci_type.id.to_s}, true).and_call_original
        get(:list, controller_params(ci_type_id: ci_type.id))
        assert_response(200)
        expect(Cmdb::CiType).to have_received(:find_from_cache)
        products = JSON.parse(response.body)['products']
        product_ids = products.map { |p| p['id'] }
        expect(product_ids).to include(product.id)
      end

      it 'handles invalid ci_type_id gracefully' do
        product = create_itil_product(status: 2)
        invalid_id = @account.ci_types.maximum(:id) + 999
        allow(Cmdb::CiType).to receive(:find_from_cache).with({id: invalid_id.to_s}, true).and_return(nil)
        get(:list, controller_params(ci_type_id: invalid_id))
        assert_response(200)
        expect(Cmdb::CiType).to have_received(:find_from_cache)
        products = JSON.parse(response.body)['products']
        product_ids = products.map { |p| p['id'] }
        expect(product_ids).to include(product.id)
      end
    end

    describe 'privilege checks for #list' do
      include GroupHelper
      include WorkspaceHelper
      include RolesHelper

      before do
        @account.reload
        stub_private_api
      end

      let(:product) { create_itil_product }

      context 'with admin_tasks privilege' do
        before do
          @test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[admin_tasks])
          ws_info = {
            role: @test_role.id,
            workspace_info: [
              { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @test_role.id, role_type: 2 }] },
              { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @test_role.id, role_type: 2 }] }
            ]
          }
          @privileged_agent = add_test_esm_agent(@account, ws_info)
          login_as(@privileged_agent)
        end

        it 'allows access to list products' do
          get :list, controller_params
          expect(response).to be_successful
          expect(JSON.parse(response.body)).to have_key('products')
        end

        it 'performs filtering by ci_type_id in list' do
          hardware = @account.ci_types.hardware
          product_with_hardware = create_itil_product(ci_type_id: hardware.id)
          get :list, controller_params(ci_type_id: hardware.id)
          expect(response).to be_successful
          products = JSON.parse(response.body)['products']
          product_ids = products.map { |p| p['id'] }
          expect(product_ids).to include(product_with_hardware.id)
        end
      end

      context 'when user does not have admin_tasks privilege' do
        before do
          @no_privilege_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [])
          ws_info = {
            role: @no_privilege_role.id,
            workspace_info: [
              { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @no_privilege_role.id, role_type: 2 }] }
            ]
          }
          @unprivileged_agent = add_test_esm_agent(@account, ws_info)
          login_as(@unprivileged_agent)
        end

        it 'denies access to list products' do
          get :list, controller_params
          expect(response.status).to eq(403)
          match_json(request_error_pattern(:access_denied))
        end
      end

      context 'with view_ci privilege' do
        before do
          @view_ci_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_ci])
          ws_info = {
            role: @view_ci_role.id,
            workspace_info: [
              { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @view_ci_role.id, role_type: 2 }] }
            ]
          }
          @view_ci_agent = add_test_esm_agent(@account, ws_info)
          login_as(@view_ci_agent)
        end

        it 'allows access to list products' do
          get :list, controller_params
          expect(response).to be_successful
          expect(JSON.parse(response.body)).to have_key('products')
        end
      end

      context 'with manage_ci privilege' do
        before do
          @manage_ci_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_ci])
          ws_info = {
            role: @manage_ci_role.id,
            workspace_info: [
              { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @manage_ci_role.id, role_type: 2 }] }
            ]
          }
          @manage_ci_agent = add_test_esm_agent(@account, ws_info)
          login_as(@manage_ci_agent)
        end

        it 'allows access to list products' do
          get :list, controller_params
          expect(response).to be_successful
          expect(JSON.parse(response.body)).to have_key('products')
        end
      end

      context 'with edit_service_catalog privilege' do
        before do
          @edit_catalog_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[edit_service_catalog])
          ws_info = {
            role: @edit_catalog_role.id,
            workspace_info: [
              { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @edit_catalog_role.id, role_type: 2 }] }
            ]
          }
          @catalog_agent = add_test_esm_agent(@account, ws_info)
          login_as(@catalog_agent)
        end

        it 'allows access to list products' do
          get :list, controller_params
          expect(response).to be_successful
          expect(JSON.parse(response.body)).to have_key('products')
        end
      end

      context 'with manage_dispatch_rules privilege' do
        before do
          @dispatch_rules_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_dispatch_rules])
          ws_info = {
            role: @dispatch_rules_role.id,
            workspace_info: [
              { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @dispatch_rules_role.id, role_type: 2 }] }
            ]
          }
          @dispatch_rules_agent = add_test_esm_agent(@account, ws_info)
          login_as(@dispatch_rules_agent)
        end

        it 'allows access to list products' do
          get :list, controller_params
          expect(response).to be_successful
          expect(JSON.parse(response.body)).to have_key('products')
        end
      end

      context 'with create_and_edit_purchase_orders privilege' do
        before do
          @purchase_orders_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[create_and_edit_purchase_orders])
          ws_info = {
            role: @purchase_orders_role.id,
            workspace_info: [
              { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @purchase_orders_role.id, role_type: 2 }] }
            ]
          }
          @purchase_orders_agent = add_test_esm_agent(@account, ws_info)
          login_as(@purchase_orders_agent)
        end

        it 'allows access to list products' do
          get :list, controller_params
          expect(response).to be_successful
          expect(JSON.parse(response.body)).to have_key('products')
        end
      end

      context 'with multiple privileges' do
        before do
          @multi_privilege_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_ci manage_dispatch_rules])
          ws_info = {
            role: @multi_privilege_role.id,
            workspace_info: [
              { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @multi_privilege_role.id, role_type: 2 }] }
            ]
          }
          @multi_privilege_agent = add_test_esm_agent(@account, ws_info)
          login_as(@multi_privilege_agent)
        end

        it 'allows access to list products' do
          get :list, controller_params
          expect(response).to be_successful
          expect(JSON.parse(response.body)).to have_key('products')
        end
      end

      after do
        stub_public_api
      end

    end

    describe 'Custom agent with view_ci privilege access' do
      let(:view_ci_role) { create_role(name: Faker::Name.name, privilege_list: ['view_ci']) }
      let(:view_ci_agent) { add_test_agent(@account, role: view_ci_role.id) }
      let(:non_view_ci_role) { create_role(name: Faker::Name.name, privilege_list: ['manage_tickets']) }
      let(:non_view_ci_agent) { add_test_agent(@account, role: non_view_ci_role.id) }
      let(:product) { create_itil_product }

      it 'allows access to index when custom agent has view_ci privilege' do
        create_session(view_ci_agent)
        get(:index, params: controller_params({})[:params])
        expect(response).to have_http_status(:ok)
      end

      it 'returns products data in the response' do
        create_session(view_ci_agent)
        get(:index, params: controller_params({})[:params])
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('products')
      end

      it 'allows access to search when custom agent has view_ci privilege' do
        create_session(view_ci_agent)
        get(:search, params: controller_params(q: 'test')[:params])
        expect(response).to have_http_status(:ok)
      end

      it 'returns search results in the response' do
        create_session(view_ci_agent)
        get(:search, params: controller_params(q: product.name)[:params])
        expect(response).to have_http_status(:ok)
      end

      it 'allows access to show when custom agent has view_ci privilege' do
        create_session(view_ci_agent)
        get(:show, params: controller_params(id: product.id)[:params])
        expect(response).to have_http_status(:ok)
      end

      it 'returns the specific product data' do
        create_session(view_ci_agent)
        get(:show, params: controller_params(id: product.id)[:params])
        expect(response).to have_http_status(:ok)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['product']['id']).to eq(product.id)
      end

      it 'denies access to index when agent does not have view_ci privilege' do
        create_session(view_ci_agent)
        create_session(non_view_ci_agent)
        get(:index, params: controller_params({})[:params])
        expect(response).to have_http_status(:forbidden)
      end

      it 'denies access to search when agent does not have view_ci privilege' do
        create_session(non_view_ci_agent)
        get(:search, params: controller_params(q: 'test')[:params])
        expect(response).to have_http_status(:forbidden)
      end

      it 'denies access to show when agent does not have view_ci privilege' do
        create_session(non_view_ci_agent)
        get(:show, params: controller_params(id: product.id)[:params])
        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
