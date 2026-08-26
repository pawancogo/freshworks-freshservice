require_relative '../../spec_helper'

module Pom
  RSpec.describe PurchaseOrdersController, type: :controller, v2_controller: true do
    routes { Pom::Engine.routes }
    include(WorkspaceTestHelper)
    include(ControllerTestHelper)
    include WorkspacesHelper
    include Pom::PurchaseOrderHelper
    include AccountHelper
    include ApiV2Helper

    before_all do
      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!
      @account.add_features(['purchase_order'])
    end

    before do
      setup
      primary_workspace = Workspace.primary_workspace
      test_role = @account.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
          { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      Pom::PurchaseOrder.destroy_all
    end
    def request_params
      { :version => "v2", :format => :json }
    end
    it("create with invalid params") do
      post(:create, construct_params(:invalid_param => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_param", :invalid_field)])
    end
    it("create with empty name field") do
      params = get_params
      params[:name] = ""
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("Has 0 characters, it should have minimum of 1 characters and can have maximum of 255 characters").to(eq(response_data[:errors][0][:message]))
    end
    it("create with name more than 255 chars") do
      params = get_params
      params[:name] = Faker::Lorem.characters(number: 260)
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("Has 260 characters, it should have minimum of 1 characters and can have maximum of 255 characters").to(eq(response_data[:errors][0][:message]))
    end
    it("create with name not a string") do
      params = get_params
      params[:name] = 1
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("name", "The value provided is of type Integer.It should be of type String", :code => :datatype_mismatch)])
    end
    it("create with empty vendor field") do
      params = get_params
      params[:vendor_id] = ""
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("vendor_id", "The value provided is of type String.It should be of type Positive Integer", :code => :datatype_mismatch)])
    end
    it("create with empty shipping address field") do
      params = get_params
      params[:shipping_address] = ""
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("shipping_address", :blank, :code => :invalid_value)])
    end
    it("create with empty billing address field") do
      params = get_params
      params[:billing_address] = ""
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("It should not be blank as this is a mandatory field").to(eq(response_data[:errors][0][:message]))
    end
    it("create with invalid discount tax shipping") do
      params = get_params
      params[:discount_percentage] = Faker::Lorem.characters(number: 10)
      params[:tax_percentage] = Faker::Lorem.characters(number: 10)
      params[:shipping_cost] = Faker::Lorem.characters(number: 10)
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("The value provided is of type String.Number should be greater or equal to zero").to(eq(response_data[:errors][0][:message]))
      expect("The value provided is of type String.Number should be greater or equal to zero").to(eq(response_data[:errors][1][:message]))
      expect("The value provided is of type String.Number should be greater or equal to zero").to(eq(response_data[:errors][2][:message]))
    end
    it("create with nagative discount tax shipping value") do
      params = get_params
      params[:discount_percentage] = -10
      params[:tax_percentage] = -20.0
      params[:shipping_cost] = -30.0
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("Number should be greater or equal to zero").to(eq(response_data[:errors][0][:message]))
      expect("Number should be greater or equal to zero").to(eq(response_data[:errors][1][:message]))
      expect("Number should be greater or equal to zero").to(eq(response_data[:errors][2][:message]))
    end
    it("create with discount more than 100") do
      params = get_params
      params[:discount_percentage] = 102
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("Number should be less or equal to 100").to(eq(response_data[:errors][0][:message]))
    end
    it("create with billing same as shipping true") do
      params = get_params_with_items
      params[:billing_same_as_shipping] = true
      post(:create, construct_params(params))
      assert_response(201)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_order"]["billing_address"]).to(eq(json_data["purchase_order"]["shipping_address"]))
    end
    it("create with billing same as shipping true and null billing address") do
      params = get_params_with_items
      params[:billing_same_as_shipping] = true
      params[:billing_address] = ""
      post(:create, construct_params(params))
      assert_response(201)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_order"]["billing_address"]).to(eq(json_data["purchase_order"]["shipping_address"]))
    end
    it("create with billing same as shipping false") do
      params = get_params_with_items
      post(:create, construct_params(params))
      assert_response(201)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_order"]["billing_address"]).to_not(eq(json_data["purchase_order"]["shipping_address"]))
    end
    it("create with valid params") do
      po_name = Faker::Name.name
      params = get_params_with_items
      params[:name] = po_name
      post(:create, construct_params(params))
      assert_response(201)
      purchase_order = PurchaseOrder.find_by(:name => po_name)
      expect(purchase_order).to_not(be_nil)
    end
    it("create with expected delivery date allow only date") do
      params = get_params_with_items
      params[:expected_delivery_date] = "2050-03-01T20:50:30.304+05:30"
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("It should be a valid date in the 'yyyy-mm-dd' format").to(eq(response_data[:errors][0][:message]))
    end
    it("create with invalid currency code") do
      params = get_params_with_items
      params[:currency_code] = 123
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("The value provided is of type Integer.It should be of type String").to(eq(response_data[:errors][0][:message]))
    end
    it("create with no currency code") do
      params = get_params_with_items
      params.delete(:currency_code)
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("This field cannot be empty").to(eq(response_data[:errors][0][:message]))
    end
    it("create with invalid conversion rate") do
      params = get_params_with_items
      params[:conversion_rate] = "75.0"
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("The value provided is of type String.Number should be greater than zero").to(eq(response_data[:errors][0][:message]))
    end
    it('create with valid vendor_id and assert with purchase order request parameters') do
      po_name = Faker::Name.name
      params = get_params_with_items
      params[:name] = po_name
      post(:create, construct_params(params))
      assert_response(201)
      purchase_order = PurchaseOrder.find_by(name: po_name)
      expect(purchase_order).to_not(be_nil)
      expect(purchase_order.vendor_id).to(eq(params[:vendor_id]))
    end
    it('should return header link if purchase order count is greater than 30') do
      31.times do
        po_name = Faker::Name.name
        create_purchase_order(po_name)
      end
      get(:index, controller_params)
      expect(response.headers['Link']).to(eq("<http://#{@request.host}/api/v2/purchase_orders?page=2>; rel=\"next\""))
    end
    it('should not return header link if purchase order count is less than or equal to 30') do
      30.times do
        po_name = Faker::Name.name
        create_purchase_order(po_name)
      end
      get(:index, controller_params)
      expect(response.headers['Link']).to(eq(nil))
    end
    it("show purchase order with workspace") do
        workspace = create_workspace(:primary => false)
        purchase_order = create_purchase_order(Faker::Name.name, {workspace_id: workspace.display_id, vendor_id: get_vendor_id})
        purchase_role = create_role(:name => Faker::Name.name, :privilege_list => (["view_purchase_orders"]))
        user = add_test_esm_agent(@account, :workspace_info => ([{ :workspace_id => workspace.display_id, :roles => ([{ :role_id => purchase_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }]) }]))
        login_as(user)
        get(:show, controller_params(:id => purchase_order.display_id))
        assert_response(200)
        json_data = JSON.parse(@response.body)
        expect(workspace.display_id).to(eq(json_data['purchase_order']['workspace_id']))
    end
    it("show purchase order in single workspace mode") do
      allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
      workspace = create_workspace(primary: false)
      purchase_order = create_purchase_order(Faker::Name.name, {workspace_id: workspace.display_id, vendor_id: get_vendor_id})
      purchase_role = create_role(name: Faker::Name.name, privilege_list: (['view_purchase_orders']))
      user = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: workspace.display_id, roles: ([{ role_id: purchase_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]) }]))
      login_as(user)
      get(:show, controller_params(id: purchase_order.display_id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data['purchase_order'].key?('workspace_id')).to(eq(true))
    end
    it("show purchase order from archived workspace") do
      archived_workspace = create_workspace({primary: false, state: Workspace::WORKSPACE_STATE[:archived]})
      test_role = create_role(name: 'view_purchase_orders', privilege_list: %w[view_purchase_orders])
      ws_info = {
        workspace_info: [
          { workspace_id: archived_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      purchase_order = create_purchase_order(Faker::Name.name, {workspace_id: archived_workspace.display_id, vendor_id: get_vendor_id})
      get(:show, controller_params(id: purchase_order.display_id, workspace_id: archived_workspace.display_id))
      assert_response(403)
    end
    it("create purchase order without workspace") do
      begin
        (params = get_params_with_items
        post(:create, construct_params(params))
        assert_response(201)
        json_data = JSON.parse(@response.body)
        expect(Workspace.primary_workspace.display_id).to(eq(json_data["purchase_order"]["workspace_id"])))
      end
    end
    it("create purchase order in global workspace") do
      begin
        (params = get_params_with_items
        params[:workspace_id] = @account.global_workspace_from_cache.display_id
        post(:create, construct_params(params))
        assert_response(400)
        match_json([bad_request_error_pattern("workspace_id", "Invalid Workspace", :code => :invalid_value)]))
      end
    end
    it("create purchase order in a workspace") do
      begin
        test_workspace = create_workspace(primary: false)
        primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_purchase_orders create_and_edit_purchase_orders])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
            { workspace_id: test_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
        allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
        params = get_params_with_items
        params[:workspace_id] = test_workspace.display_id
        post(:create, construct_params(params))
        assert_response(201)
        json_data = JSON.parse(@response.body)
        expect(test_workspace.display_id).to(eq(json_data['purchase_order']['workspace_id']))
      end
    end
    it("create purchase order in a archived workspace") do
      begin
        archived_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:archived], primary: false)
        params = get_params_with_items
        purchase_role = create_role(:name => Faker::Name.name, :privilege_list => (["view_purchase_orders", "create_and_edit_purchase_orders"]))
        user = add_test_esm_agent(@account, :workspace_info => ([{ :workspace_id => Workspace.primary_workspace.display_id, :roles => ([{ :role_id => purchase_role.id, :scope => User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"] }]) }]))
        login_as(user)
        params[:workspace_id] = archived_workspace.display_id
        post(:create, construct_params(params))
        assert_response(403)
      end
    end
    it("create purchase order in a draft workspace") do
      begin
        draft_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:draft], primary: false)
        params = get_params_with_items
        params[:workspace_id] = draft_workspace.display_id
        post(:create, construct_params(params))
        assert_response(403)
      end
    end
    it("create with more than 15 items") do
      params = get_params_with_items
      purchase_item_arr = []
      16.times do |index|
        purchase_item_arr.push(:item_name => Faker::Name.name, :item_type => 3, :description => Faker::Name.name, :cost => 77.3, :quantity => 2, :tax_percentage => 10.5)
      end
      params[:purchase_items] = purchase_item_arr
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("Purchase items should not exceed 15 items per order").to(eq(response_data[:errors][0][:message]))
    end
    it("create with item type one and two valid") do
      params = get_params_with_items_type_one
      post(:create, construct_params(params))
      assert_response(201)
    end
    it("create with item type one invalid item id") do
      params = get_params_with_items_type_one
      params[:purchase_items][0][:item_id] = 100000
      params[:purchase_items][1][:item_id] = 100000
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("Invalid product").to(eq(response_data[:errors][0][:message]))
      expect("Invalid software").to(eq(response_data[:errors][1][:message]))
    end
    it("get with valid id") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      get(:show, controller_params(:id => purchase_order.display_id))
      assert_response(200)
    end
    it("get with invalid id") do
      purchase_order = create_purchase_order
      get(:show, controller_params(:id => (purchase_order.display_id + 1)))
      assert_response(404)
    end
    it("products with invalid id") do
      purchase_order = create_purchase_order
      get(:products, controller_params(:id => (purchase_order.display_id + 1000)))
      assert_response(404)
    end
    it("delete with valid id") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      delete(:destroy, controller_params(:id => purchase_order.display_id))
      assert_response(204)
      expect(PurchaseOrder.find_by(:id => purchase_order.id).nil?).to(eq(true))
    end
    it("destroy with invalid id") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      delete(:destroy, construct_params(:id => (purchase_order.display_id + 1)))
      assert_response(404)
    end
    it("delete po also destroy po items") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      purchase_order_item_id = purchase_order.item_ids.first
      delete(:destroy, construct_params(:id => purchase_order.display_id))
      assert_response(204)
      expect(PurchaseOrder.find_by(:name => po_name).nil?).to(eq(true))
      expect(PurchaseOrderItem.find_by(:id => purchase_order_item_id).nil?).to(eq(true))
    end
    it("index") do
      get(:index, controller_params)
      assert_response(200)
    end
    it("index with paginate") do
      create_purchase_order
      create_purchase_order
      get(:index, controller_params(:page => 1, :per_page => 1))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_orders"].length).to(eq(1))
    end
    it("index with invalid paginate") do
      get(:index, controller_params(:page => "invalid", :per_page => "invalid"))
      assert_response(400)
    end
    it("index with sort by id") do
      id1 = create_purchase_order.display_id
      id2 = create_purchase_order.display_id
      get(:index, controller_params(order_by: 'id', order_type: 'desc'))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(id2).to(eq(json_data["purchase_orders"][0]["id"]))
      expect(id1).to(eq(json_data["purchase_orders"][1]["id"]))
    end
    it("index with sort by total cost") do
      params = get_params_with_items(:api_call => false)
      params[:items_attributes][0][:cost] = 77.3
      id1 = create_purchase_order(nil, params).display_id
      params[:items_attributes][0][:cost] = 63.3
      id2 = create_purchase_order(nil, params).display_id
      get(:index, controller_params(:order_by => "total_cost", :order_type => "asc"))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(id2).to(eq(json_data["purchase_orders"][0]["id"]))
      expect(id1).to(eq(json_data["purchase_orders"][1]["id"]))
    end
    it("index with sort by expected delivery date") do
      params = get_params_with_items(:api_call => false)
      params[:expected_delivery_date] = "2021-02-01"
      id1 = create_purchase_order(nil, params).display_id
      params[:expected_delivery_date] = "2020-02-01"
      id2 = create_purchase_order(nil, params).display_id
      get(:index, controller_params(:order_by => "expected_delivery_date", :order_type => "asc"))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(id2).to(eq(json_data["purchase_orders"][0]["id"]))
      expect(id1).to(eq(json_data["purchase_orders"][1]["id"]))
    end
    it("index with sort invalid") do
      params = get_params_with_items(:api_call => false)
      params[:items_attributes][0][:cost] = 77.3
      id1 = create_purchase_order(nil, params).display_id
      params[:items_attributes][0][:cost] = 63.3
      id2 = create_purchase_order(nil, params).display_id
      get(:index, controller_params(:order_by => "invalid", :order_type => "invalid "))
      assert_response(400)
      json_data = JSON.parse(@response.body)
      expect(json_data['errors'][0]['message']).to eql("It should be one of these values: 'asc,desc,ASC,DESC'")
    end
    it('should index with sort by name asc') do
      name1 = create_purchase_order('ZZZ').name
      name2 = create_purchase_order('CCC').name
      get :index, controller_params(order_by: 'name', order_type: 'asc')
      assert_response 200

      json_data = JSON.parse(@response.body)
      assert_equal json_data['purchase_orders'][0]['name'], name2
      assert_equal json_data['purchase_orders'][1]['name'], name1
    end

    it('should index with sort by name desc') do
      name1 = create_purchase_order('CCC').name
      name2 = create_purchase_order('ZZZ').name
      get :index, controller_params(order_by: 'name', order_type: 'desc')
      assert_response 200

      json_data = JSON.parse(@response.body)
      assert_equal json_data['purchase_orders'][0]['name'], name2
      assert_equal json_data['purchase_orders'][1]['name'], name1
    end

    it("index with filter vendor id") do
      po1 = create_purchase_order
      po2 = create_purchase_order
      id1 = po1.display_id
      vendor_id = po1.vendor_id
      get(:index, controller_params(:filter => ("[{\"condition\":\"vendor_id\",\"operator\":\"is_in\",\"value\":\"#{vendor_id}\"}]")))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_orders"].length).to(eq(1))
      expect(json_data["purchase_orders"][0]["id"]).to(eq(id1))
    end
    it("index with filter total cost") do
      po1 = create_purchase_order("po_name", get_params_with_items_type_one(:api_call => false))
      po2 = create_purchase_order
      id1 = po1.display_id
      po1.total_cost = 50000
      po1.save
      get(:index, controller_params(:filter => ("[{\"condition\":\"total_cost\",\"operator\":\"is_greater_than_or_equal\",\"value\":\"#{po1.total_cost}\"}]")))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_orders"].length).to(eq(1))
      expect(json_data["purchase_orders"][0]["id"]).to(eq(id1))
    end
    it("index with filter created at") do
      po1 = create_purchase_order("po_name", get_params_with_items_type_one(:api_call => false))
      po2 = create_purchase_order
      id1 = po1.display_id
      po1.created_at = Date.today
      po1.save
      get(:index, controller_params(:filter => "[{\"condition\":\"created_at\",\"operator\":\"is_greater_than\",\"value\":\"yesterday\"}]"))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_orders"].length).to(eq(1))
      expect(json_data["purchase_orders"][0]["id"]).to(eq(id1))
    end
    it("index with filter status id") do
      po1 = create_purchase_order("po_name", get_params_with_items_type_one(:api_call => false))
      po2 = create_purchase_order
      id1 = po1.display_id
      po1.status_id = 30
      po1.save
      get(:index, controller_params(:filter => "[{\"condition\":\"status_id\",\"operator\":\"is_in\",\"value\":\"30,35\"}]"))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["purchase_orders"].length).to(eq(1))
      expect(json_data["purchase_orders"][0]["id"]).to(eq(id1))
    end

    it('index with private api query param to include custom_fields and purchase_items, but the response shall not include them') do
      create_purchase_order(Faker::Name.name, get_purchase_order_hash_with_items_custom_fields)

      stub_private_api
      get(:index, controller_params({version: 'private', include: 'custom_fields,purchase_items'}))
      assert_response 200

      json_data = JSON.parse(@response.body)
      po_data = json_data['purchase_orders']
      expect(po_data).to be_an_instance_of(Array)
      expect(po_data.size).to eq(1)
      expect(po_data.first).to be_an_instance_of(Hash)
      expect(po_data.first.keys).not_to include('custom_fields')
      expect(po_data.first.keys).not_to include('purchase_items')
    end

    it('index with query param to include custom_fields in the response') do
      purchase_order = create_purchase_order(Faker::Name.name, get_purchase_order_hash_with_items_custom_fields)

      get(:index, controller_params({include: 'custom_fields'}))
      assert_response 200

      json_data = JSON.parse(@response.body)
      po_data = json_data['purchase_orders']
      expect(po_data).to be_an_instance_of(Array)
      expect(po_data.size).to eq(1)
      expect(po_data.first).to be_an_instance_of(Hash)
      expect(po_data.first.keys).to include('custom_fields')
      expect(po_data.first.keys).not_to include('purchase_items')
      assert_equal po_data.first['custom_fields'], purchase_order.custom_fields
    end

    it('index with query param to include purchase_items in the response') do
      purchase_order = create_purchase_order(Faker::Name.name, get_purchase_order_hash_with_items)

      get(:index, controller_params({include: 'purchase_items'}))
      assert_response 200

      json_data = JSON.parse(@response.body)
      po_data = json_data['purchase_orders']
      expect(po_data).to be_an_instance_of(Array)
      expect(po_data.size).to eq(1)
      expect(po_data.first).to be_an_instance_of(Hash)
      expect(po_data.first.keys).to include('purchase_items')
      expect(po_data.first.keys).not_to include('custom_fields')

      po_items = po_data.first['purchase_items']
      expect(po_items).to be_an_instance_of(Array)
      expect(po_items.size).to eq(2)
      expect(po_items.first).to be_an_instance_of(Hash)

      po_item1 = po_items.first
      expect(po_item1.keys).to match_array(%w(id item_id item_name item_type description cost quantity received tax_percentage total_cost created_at updated_at))
      expect(po_item1['id']).to eq(purchase_order.purchase_items.first.id)

      po_item2 = po_items.second
      expect(po_item2.keys).to match_array(%w(id item_id item_name item_type description cost quantity received tax_percentage total_cost created_at updated_at))
      expect(po_item2['id']).to eq(purchase_order.purchase_items.second.id)
    end

    it('not index with query param include set to empty, returns 400') do
      get(:index, controller_params({include: ''}))
      assert_response(400)

      json_data = JSON.parse(@response.body).with_indifferent_access
      expect(json_data[:description]).to eq('Validation failed')
      expect(json_data[:errors][0][:field]).to eq('include')
      expect(json_data[:errors][0][:message]).to eq('It should be one of these values: \'custom_fields, purchase_items\'')
      expect(json_data[:errors][0][:code]).to eq('invalid_value')
    end

    it('not index with query param include set to some unsupported value, returns 400') do
      get(:index, controller_params({include: 'unsupported_value'}))
      assert_response(400)

      json_data = JSON.parse(@response.body).with_indifferent_access
      expect(json_data[:description]).to eq('Validation failed')
      expect(json_data[:errors][0][:field]).to eq('include')
      expect(json_data[:errors][0][:message]).to eq('It should be one of these values: \'custom_fields, purchase_items\'')
      expect(json_data[:errors][0][:code]).to eq('invalid_value')
    end

    it('index with query param to include purchase_items in the response but the purchase order does not contain purchase items') do
      po_name = Faker::Name.name
      create_purchase_order(po_name, {po_number: 'PO-4321', vendor_id: get_vendor_id, shipping_address: Faker::Address.secondary_address, billing_address: Faker::Address.secondary_address})

      get(:index, controller_params({include: 'purchase_items'}))
      assert_response 200

      json_data = JSON.parse(@response.body)
      po_data = json_data['purchase_orders']
      expect(po_data).to be_an_instance_of(Array)
      expect(po_data.size).to eq(1)
      expect(po_data.first).to be_an_instance_of(Hash)
      expect(po_data.first.keys).to include('purchase_items')
      expect(po_data.first.keys).not_to include('custom_fields')

      po_items = po_data.first['purchase_items']
      expect(po_items).to be_an_instance_of(Array)
      expect(po_items.size).to eq(0)
    end

    it('index with query param to include custom_fields and purchase_items in the response') do
      create_purchase_order(Faker::Name.name, get_purchase_order_hash_with_items)
      create_purchase_order(Faker::Name.name, get_purchase_order_hash_with_items)

      get(:index, controller_params({include: 'custom_fields,purchase_items'}))
      assert_response 200

      json_data = JSON.parse(@response.body)
      po_data = json_data['purchase_orders']
      expect(po_data).to be_an_instance_of(Array)
      expect(po_data.size).to eq(2)

      expect(po_data.first).to be_an_instance_of(Hash)
      expect(po_data.first.keys).to include('purchase_items')
      expect(po_data.first.keys).to include('custom_fields')

      expect(po_data.second).to be_an_instance_of(Hash)
      expect(po_data.second.keys).to include('purchase_items')
      expect(po_data.second.keys).to include('custom_fields')
    end

    it("validate custom fields invalid") do
      params = get_params_with_items
      params[:custom_fields] = { :invalid_custom_field_key => true }
      post(:create, construct_params(params))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect('Unexpected/invalid field in request').to(eq(response_data[:errors][0][:message]))
    end

    it('should update status of given purchase order ids') do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      params = {}
      params[:purchase_orders] = {}
      params[:purchase_orders][:ids] = [purchase_order.display_id]
      params[:purchase_orders][:status] = 'cancelled'

      post(:status, construct_params(params))

      assert_response(200)
    end

    context 'when agent tries to update status of purchase order of an unprivileged workspace' do
      it('should not allow to update the status and return 400') do
        po_name = Faker::Name.name
        purchase_order = create_purchase_order(po_name)
        params = {}
        params[:purchase_orders] = {}
        params[:purchase_orders][:ids] = [purchase_order.display_id]
        params[:purchase_orders][:status] = 'cancelled'
        allow_any_instance_of(User).to receive(:user_workspace_ids).with(:create_and_edit_purchase_orders).and_return([])

        post(:status, construct_params(params))

        assert_response(400)
        response_data = parse_response(response.body).deep_symbolize_keys
        expect(purchase_order.display_id).to(eq(response_data[:purchase_orders][0][:id]))
        expect('id').to(eq(response_data[:purchase_orders][0][:errors][0][:field]))
        expect('invalid_value').to(eq(response_data[:purchase_orders][0][:errors][0][:code]))
      end
    end

    it("update fields") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name, get_purchase_order_hash_with_items_custom_fields)
      po_id = purchase_order.display_id
      vendor_id = get_vendor_id
      params = purchase_order_pattern_payload(purchase_order)
      params[:purchase_order][:name] = "update name"
      params[:purchase_order][:vendor_details] = "update vendor details"
      params[:purchase_order][:vendor_id] = vendor_id
      params[:purchase_order][:expected_delivery_date] = "2020-01-10"
      params[:purchase_order][:shipping_address] = "update sd"
      params[:purchase_order][:purchase_items][0][:item_name] = "item1"
      params[:purchase_order][:purchase_items][1][:item_name] = "item2"
      post(:update, construct_params({ :id => po_id }.merge!(params)))
      assert_response(200)
      updated_order = PurchaseOrder.find_by(:display_id => po_id)
      expect("update name").to(eq(updated_order.name))
      expect("update vendor details").to(eq(updated_order.vendor_details))
      expect(vendor_id).to(eq(updated_order.vendor_id))
      expect("2020-01-10").to(eq(updated_order.expected_delivery_date.strftime("%Y-%m-%d")))
      expect("update sd").to(eq(updated_order.shipping_address))
      expect(1).to(eq(PurchaseOrderItem.where(:purchase_order_id => updated_order.id, :name => "item1").count))
    end
    it("status update failed") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      purchase_order.status_id = 25
      purchase_order.save!
      purchase_order.status_id = 15
      purchase_order.save!
      params = {}
      params[:purchase_order] = {}
      params[:purchase_order][:name] = "asdasd"
      params[:purchase_order][:status] = 20
      post(:update, construct_params({ :id => purchase_order.display_id }.merge(params)))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("This field cannot be updated in status update call").to(eq(response_data[:errors][0][:message]))
    end
    it("status update success") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      purchase_order.status_id = 25
      purchase_order.save!
      params = {}
      params[:purchase_order] = {}
      params[:purchase_order][:status] = 10
      post(:update, construct_params({ :id => purchase_order.display_id }.merge(params)))
      assert_response(200)
    end
    it("edit add items") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name, get_purchase_order_hash_with_items)
      po_id = purchase_order.display_id
      params = purchase_order_pattern_payload(purchase_order)
      params[:purchase_order][:expected_delivery_date] = "2020-01-10"
      (params[:purchase_order][:purchase_items] << fake_purchase_item)
      post(:update, construct_params({ :id => po_id }.merge(params)))
      assert_response(200)
      expect(3).to(eq(PurchaseOrderItem.where(:purchase_order_id => purchase_order.id).count))
    end
    it("edit delete items") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      po_id = purchase_order.display_id
      params = purchase_order_pattern_payload(purchase_order)
      params[:purchase_order][:expected_delivery_date] = "2020-01-10"
      params[:purchase_order][:purchase_items].delete_at(0)
      post(:update, construct_params({ :id => po_id }.merge(params)))
      assert_response(200)
      expect(1).to(eq(PurchaseOrderItem.where(:purchase_order_id => purchase_order.id).count))
    end
    it("send for approvals") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      patch(:send_for_approval, construct_params(:id => purchase_order.display_id, :approval_type => 1, :approvers_ids => ([@account.users.technicians.last.id])))
      purchase_order.reload
      expect(1).to(eq(purchase_order.approvals.count))
    end
    it("resend approvals") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      purchase_order.status_id = 35
      purchase_order.save!
      approval = FactoryBot.create(:itil_approvals, user: @account.users.last, member: @account.agents.last.user, approvable_id: purchase_order.id, approvable_type: 'Pom::PurchaseOrder', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone), level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      approval.reload
      patch(:resend_approval, construct_params(:id => purchase_order.display_id, :approvals_id => approval.id))
      approval.reload
      expect(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]).to(eq(approval.approval_status))
    end
    it("approvals") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      purchase_order.status_id = 35
      purchase_order.save!
      approval = FactoryBot.create(:itil_approvals, user: @account.users.last, member: @account.agents.last.user, approvable_id: purchase_order.id, approvable_type: 'Pom::PurchaseOrder', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone), level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      approval.reload
      get(:approvals, construct_params(:id => purchase_order.display_id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(1).to(eq(json_data["levels"].count))
    end
    it("cancel approval") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      purchase_order.status_id = Pom::PurchaseOrder.status_ids[:pending_approval]
      purchase_order.save!
      approval = FactoryBot.create(:itil_approvals, user: @account.users.last, member: @account.agents.last.user, approvable_id: purchase_order.id, approvable_type: 'Pom::PurchaseOrder', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone), level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      patch(:cancel_approval, construct_params(:id => purchase_order.display_id, :approvals_id => approval.id))
      approval.reload
      expect(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]).to(eq(approval.approval_status))
    end
    it("retain last status of po if approval cancelled") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      purchase_order.status_id = Pom::PurchaseOrder.status_ids[:rejected]
      purchase_order.save!
      approval1 = FactoryBot.create(:itil_approvals, user: @account.users.last, member: @account.agents.last.user, approvable_id: purchase_order.id, approvable_type: 'Pom::PurchaseOrder', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone), level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      approval1.reload
      approval2 = FactoryBot.create(:itil_approvals, user: @account.users.last, member: @account.requesters.last, approvable_id: purchase_order.id, approvable_type: 'Pom::PurchaseOrder', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone), level_id: 2, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      patch(:resend_approval, construct_params(:id => purchase_order.display_id, :approvals_id => approval2.id))
      approval2.reload
      expect(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]).to(eq(approval2.approval_status))
      purchase_order.reload
      expect(purchase_order.status_id).to(eq("pending_approval"))
      patch(:cancel_approval, construct_params(:id => purchase_order.display_id, :approvals_id => approval2.id))
      approval2.reload
      expect(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]).to(eq(approval2.approval_status))
      purchase_order.reload
      expect(purchase_order.status_id).to(eq("rejected"))
    end
    it("if cancel po is cancelling all approvals") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      purchase_order.status_id = Pom::PurchaseOrder.status_ids[:pending_approval]
      purchase_order.save!
      approval = FactoryBot.create(:itil_approvals, user: @account.users.last, member: @account.agents.last.user, approvable_id: purchase_order.id, approvable_type: 'Pom::PurchaseOrder', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone), level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      params = {}
      params[:purchase_order] = {}
      params[:purchase_order][:status] = Pom::PurchaseOrder.status_ids[:cancelled]
      post(:update, construct_params({ :id => purchase_order.display_id }.merge(params)))
      assert_response(200)
      approval.reload
      expect(approval.approval_status).to(eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]))
    end
    it("search po") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name)
      purchase_order.status_id = 20
      purchase_order.save!
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(purchase_order))
      get(:search_po, construct_params(:v => purchase_order.name))
      json_data = JSON.parse(@response.body)
      assert_response(200)
      expect(json_data["purchase_order"]["name"]).to(eq(purchase_order.name))
      expect(json_data["purchase_order"]["id"]).to(eq(purchase_order.display_id))
      expect(json_data["purchase_order"]["status"]).to(eq(purchase_order.status))
      get(:search_po, construct_params(:v => purchase_order.name, :page => 1))
      json_data = JSON.parse(@response.body)
      assert_response(200)
      expect(json_data["purchase_order"]["name"]).to(eq(purchase_order.name))
      expect(json_data["purchase_order"]["id"]).to(eq(purchase_order.display_id))
      expect(json_data["purchase_order"]["status"]).to(eq(purchase_order.status))

      purchase_order&.delete
    end
    it("search po with non existing name") do
      get(:search_po, construct_params(:v => "po with this name is expected not to be exist"))
      json_data = JSON.parse(@response.body)
      assert_response(200)
      expect(json_data["purchase_order"]).to(eq([]))
    end
    # purchase order receive item api test cases
    # api/v2/purchase_orders/<purchase_order_id>/receive
    def setup_receive_po(po_status = 20)
      ci_type_id = @account.ci_types.laptop.id
      @product = factory_bot_product_instance(ci_type_id)
      @vendor = factory_bot_vendor_instance
      @po = factory_bot_purchase_order_instance(@product, @vendor, po_status)
    end
    it("receive po open state") do
      setup_receive_po
      request_params = { :id => @po.display_id, :purchase_items => ([{ :line_item_id => @po.items[0].id, :received => (@po.items[0].ordered - 1) }]) }
      patch(:receive, construct_params(request_params))
      assert_response(400)
      receive_cleanup
    end
    it("receive po ordered state") do
      setup_receive_po(25)
      request_params = { :id => @po.display_id, :purchase_items => ([{ :line_item_id => @po.items[0].id, :received => (@po.items[0].ordered - 1) }]) }
      patch(:receive, construct_params(request_params))
      assert_response(200)
      receive_cleanup
    end
    it("receive po verify state chage to partly received") do
      setup_receive_po(25)
      request_params = { :id => @po.display_id, :purchase_items => ([{ :line_item_id => @po.items[0].id, :received => (@po.items[0].ordered - 1) }]) }
      patch(:receive, construct_params(request_params))
      assert_response(200)
      po = Pom::PurchaseOrder.find(@po.id)
      expect(po.status_code).to(eq(30))
      receive_cleanup
    end
    it("receive po verify state chage to received") do
      setup_receive_po(25)
      request_params = { :id => @po.display_id, :purchase_items => ([{ :line_item_id => @po.items[0].id, :received => @po.items[0].ordered }]) }
      patch(:receive, construct_params(request_params))
      assert_response(200)
      po = Pom::PurchaseOrder.find(@po.id)
      expect(po.status_code).to(eq(40))
      receive_cleanup
    end
    it("receive po with invalid quantity") do
      setup_receive_po(25)
      request_params = { :id => @po.display_id, :purchase_items => ([{ :line_item_id => @po.items[0].id, :received => (@po.items[0].ordered + 1) }]) }
      patch(:receive, construct_params(request_params))
      assert_response(400)
      receive_cleanup
    end
    it("po status change to pending approval") do
      approved_po = create_purchase_order(Faker::Name.name)
      open_po = create_purchase_order(Faker::Name.name)
      rejected_po = create_purchase_order(Faker::Name.name)
      approved_po.update(status_id: Pom::PurchaseOrder.status_ids[:approved])
      open_po.update(status_id: Pom::PurchaseOrder.status_ids[:open])
      rejected_po.update(status_id: Pom::PurchaseOrder.status_ids[:rejected])
      create_custom_string_field_po(required: true, label: ("test_field_#{DateTime.now}"))
      patch(:send_for_approval, construct_params(id: approved_po.display_id, approval_type: 1, approvers_ids: ([@account.users.technicians.last.id])))
      patch(:send_for_approval, construct_params(id: open_po.display_id, approval_type: 1, approvers_ids: ([@account.users.technicians.last.id])))
      patch(:send_for_approval, construct_params(id: rejected_po.display_id, approval_type: 1, approvers_ids: ([@account.users.technicians.last.id])))
      expect(approved_po.reload.status_code).to(eq(Pom::PurchaseOrder.status_ids[:pending_approval]))
      expect(open_po.reload.status_code).to(eq(Pom::PurchaseOrder.status_ids[:pending_approval]))
      expect(rejected_po.reload.status_code).to(eq(Pom::PurchaseOrder.status_ids[:pending_approval]))
    end
    it("po status change from ordered to partially received and received") do
        (setup_receive_po(Pom::PurchaseOrder.status_ids[:ordered])
        create_custom_string_field_po(:required => true, :label => ("test_field_#{DateTime.now}"))
        request_params = { :id => @po.display_id, :purchase_items => ([{ :line_item_id => @po.items[0].id, :received => (@po.items[0].ordered - 1) }]) }
        patch(:receive, construct_params(request_params))
        expect(@po.reload.status_code).to(eq(Pom::PurchaseOrder.status_ids[:partially_received]))
        request_params = { :id => @po.display_id, :purchase_items => ([{ :line_item_id => @po.items[0].id, :received => 1 }]) }
        patch(:receive, construct_params(request_params))
        expect(@po.reload.status_code).to(eq(Pom::PurchaseOrder.status_ids[:received]))
        receive_cleanup)
    end
    it("cancel approval status changes") do
        (po_name = Faker::Name.name
        purchase_order = create_purchase_order(po_name)
        purchase_order.status_id = Pom::PurchaseOrder.status_ids[:rejected]
        purchase_order.save!
        create_custom_string_field_po(:required => true, :label => ("test_field_#{DateTime.now}"))
        approval1 = FactoryBot.create(:itil_approvals, user: @account.users.last, member: @account.agents.last.user, approvable_id: purchase_order.id, approvable_type: 'Pom::PurchaseOrder', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone), level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
        approval1.reload
        approval2 = FactoryBot.create(:itil_approvals, user: @account.users.last, member: @account.requesters.last, approvable_id: purchase_order.id, approvable_type: 'Pom::PurchaseOrder', approval_type: Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone), level_id: 2, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        patch(:resend_approval, construct_params(:id => purchase_order.display_id, :approvals_id => approval2.id))
        approval2.reload
        expect(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]).to(eq(approval2.approval_status))
        purchase_order.reload
        expect(purchase_order.status_id).to(eq("pending_approval"))
        patch(:cancel_approval, construct_params(:id => purchase_order.display_id, :approvals_id => approval2.id))
        approval2.reload
        expect(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]).to(eq(approval2.approval_status))
        purchase_order.reload
        expect(purchase_order.status_id).to(eq("rejected")))
    end
    it("check formatting for invalid country") do
      params = get_params_with_items
      params["currency_country"] = "invalid_country"
      post(:create, construct_params(params))
      assert_response(400)
    end
    def setup_add_to_inv_po(po_status = 20)
      ci_type_id = @account.ci_types.consumable.id
      @product = factory_bot_product_instance(ci_type_id, 4)
      @vendor = factory_bot_vendor_instance
      @po = factory_bot_purchase_order_instance(@product, @vendor, po_status)
    end
    it("add hw asset to inventory") do
      Sidekiq::Testing.inline! do
        setup_receive_po(25)
        @po.items[0].received = @po.items[0].ordered
        @po.items[0].save!
        @po.status_id = 40
        @po.save!
        get(:products, construct_params(:id => @po.display_id))
        assert_response(200)
        json_data = JSON.parse(@response.body)
        add_asset_params = { :asset => ({ :asset_type_id => json_data["products"][0]["asset_type_id"], :assets => ([{ :name => json_data["products"][0]["name"], :serial_number => ("abcd-#{Time.new.strftime("%s%3N")}"), :asset_tag => "abcd" }]), :type_fields => ({ :product_3 => @product.id, :vendor_3 => @vendor.id, :acquisition_date_3 => ("#{Date.today.strftime("%Y/%m/%d")}"), :asset_state_3 => "4", :cost_3 => json_data["products"][0]["cost"] }) }) }
        post(:add_assets, construct_params({ :id => @po.display_id, :type => "hardware" }.merge!(add_asset_params)))
        assert_response(200)
        receive_cleanup
      end
    end
    it('add hw asset to inventory with currency conversion') do
      setup_receive_po
      new_po = factory_bot_purchase_order_instance(@product, @vendor, 20, {conversion_rate: 4.91, currency_code: 'BRL'})
      Sidekiq::Testing.inline! do
        setup_receive_po(25)
        new_po.items[0].received = new_po.items[0].ordered
        new_po.items[0].save!
        new_po.status_id = 40
        new_po.save!
        get(:products, construct_params(id: new_po.display_id))
        assert_response(200)
        json_data = JSON.parse(@response.body)
        add_asset_params = { asset: ({ asset_type_id: json_data['products'][0]['asset_type_id'], assets: ([{ name: json_data['products'][0]['name'], serial_number: ("abcd-#{Time.new.in_time_zone.strftime("%s%3N")}"), asset_tag: 'abcd' }]), type_fields: ({ 'product_3' => @product.id, 'vendor_3' => @vendor.id, 'acquisition_date_3' => ("#{Time.zone.today.strftime('%Y/%m/%d')}"), 'asset_state_3' => '4', 'cost_3' => json_data['products'][0]['cost'] }) }) }
        post(:add_assets, construct_params({ id: new_po.display_id, type: 'hardware' }.merge!(add_asset_params)))
        assert_response(200)
        created_asset = Account.current.config_items.find_by(asset_tag: 'abcd')
        asset_cost_value = created_asset.level_fields_and_values.select { |f| f['name'] == 'cost_3' }[0]['value'].to_f
        expect(asset_cost_value).to eq((json_data['products'][0]['cost'].to_f / new_po.conversion_rate).round(2))
        receive_cleanup
      end
    end
    it("add hw asset to inventory unique serial number validation") do
      Sidekiq::Testing.inline! do
        setup_receive_po(25)
        @po.items[0].received = @po.items[0].ordered
        @po.items[0].save!
        @po.status_id = 40
        @po.save!
        get(:products, construct_params(:id => @po.display_id))
        assert_response(200)
        json_data = JSON.parse(@response.body)
        serial_number = "abcd-#{Time.new.strftime("%s%3N")}"
        add_asset_params = { :asset => ({ :asset_type_id => json_data["products"][0]["asset_type_id"], :assets => ([{ :name => json_data["products"][0]["name"], :serial_number => serial_number, :asset_tag => "abcd" }]), :type_fields => ({ :product_3 => @product.id, :vendor_3 => @vendor.id, :acquisition_date_3 => ("#{Date.today.strftime("%Y/%m/%d")}"), :asset_state_3 => "4", :cost_3 => json_data["products"][0]["cost"] }) }) }
        post(:add_assets, construct_params({ :id => @po.display_id, :type => "hardware" }.merge!(add_asset_params)))
        assert_response(200)
        add_asset_params[:asset][:assets][0][:name] = "NAME-#{Time.new.strftime("%s%3N")}"
        add_asset_params[:asset][:assets][0][:asset_tag] = "TAG-#{Time.new.strftime("%s%3N")}"
        post(:add_assets, construct_params({ :id => @po.display_id, :type => "hardware" }.merge!(add_asset_params)))
        assert_response(400)
        json_response = JSON.parse(@response.body)
        expect(json_response["errors"][0]["message"]).to(eq("asset_serial_number is already in use"))
        receive_cleanup
      end
    end
    it("products response for sw") do
      Sidekiq::Testing.inline! do
        @product = factory_bot_sw_product_instance
        @vendor = factory_bot_vendor_instance
        @po = factory_bot_purchase_order_instance(@product, @vendor, 25)
        @po.items[0].received = @po.items[0].ordered
        @po.items[0].item_type_id = 2
        @po.items[0].save!
        @po.status_id = 40
        @po.save!
        get(:products, construct_params(:id => @po.display_id))
        assert_response(200)
        json_data = JSON.parse(@response.body)
        expect(json_data["products"]).to(eq([]))
        receive_cleanup
      end
    end
    it("add consumable asset to inventory") do
      setup_add_to_inv_po(25)
      @po.items[0].received = @po.items[0].ordered
      @po.items[0].save!
      @po.status_id = 40
      @po.save!
      get(:products, construct_params(:id => @po.display_id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      add_asset_params = { :asset => ({ :name => json_data["products"][0]["name"], :asset_type_id => json_data["products"][0]["asset_type_id"], :type_fields => ({ :product_4 => @product.id, :vendor_4 => @vendor.id, :quantity_4 => 1 }) }) }
      post(:add_assets, construct_params({ :id => @po.display_id, :type => "consumable" }.merge!(add_asset_params)))
      assert_response(200)
      receive_cleanup
    end
    it("add consumable asset to inventory with default asset tag field") do
      setup_add_to_inv_po(25)
      @po.items[0].received = @po.items[0].ordered
      @po.items[0].save!
      @po.status_id = 40
      @po.save!
      get(:products, construct_params(:id => @po.display_id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      add_asset_params = { :asset => ({ :name => json_data["products"][0]["name"], :asset_tag => "add_inventory_flow", :asset_type_id => json_data["products"][0]["asset_type_id"], :type_fields => ({ "product_4" => @product.id, "vendor_4" => @vendor.id, "quantity_4" => 1 }) }) }
      post(:add_assets, construct_params({ :id => @po.display_id, :type => "consumable" }.merge!(add_asset_params)))
      assert_response(200)
      asset = Cmdb::ConfigItem.find_by(:account => @po.account_id, :name => json_data["products"][0]["name"])
      expect("add_inventory_flow").to(eq(asset.asset_tag))
      receive_cleanup
    end
    it("update assets") do
      setup_add_to_inv_po(25)
      @po.items[0].received = @po.items[0].ordered
      @po.items[0].save!
      @po.status_id = 40
      @po.save!
      get(:products, construct_params(:id => @po.display_id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      add_asset_params = { :asset => ({ :name => json_data["products"][0]["name"], :asset_type_id => json_data["products"][0]["asset_type_id"], :type_fields => ({ :product_4 => @product.id, :vendor_4 => @vendor.id, :quantity_4 => 1 }) }) }
      post(:add_assets, construct_params({ :id => @po.display_id, :type => "consumable" }.merge!(add_asset_params)))
      assert_response(200)
      asset_display_id = Cmdb::ConfigItem.find_by(:account => @po.account_id, :name => json_data["products"][0]["name"]).display_id
      update_asset_param = { :asset_id => asset_display_id, :asset => ({ :type_fields => ({ :quantity_4 => 1 }) }) }
      put(:update_asset, construct_params({ :id => @po.display_id }.merge!(update_asset_param)))
      assert_response(200)
      receive_cleanup
    end
    it("update assets failure") do
      setup_add_to_inv_po(25)
      @po.items[0].received = @po.items[0].ordered
      @po.items[0].save!
      @po.status_id = 40
      @po.save!
      get(:products, construct_params(:id => @po.display_id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      add_asset_params = { :asset => ({ :name => json_data["products"][0]["name"], :asset_type_id => json_data["products"][0]["asset_type_id"], :type_fields => ({ :product_4 => @product.id, :vendor_4 => @vendor.id, :quantity_4 => 1 }) }) }
      post(:add_assets, construct_params({ :id => @po.display_id, :type => "consumable" }.merge!(add_asset_params)))
      assert_response(200)
      update_asset_param = { :asset_id => nil, :asset => ({ :type_fields => ({ :quantity_4 => 1 }) }) }
      put(:update_asset, construct_params({ :id => @po.display_id }.merge!(update_asset_param)))
      assert_response(400)
      receive_cleanup
    end

    context 'add_assets quantity' do
      it 'should not add hw assets if the number of assets is higher than the pending items' do
        Sidekiq::Testing.inline! do
          setup_receive_po(25)
          @po.items[0].received = 1
          @po.items[0].save!
          @po.status_id = 40
          @po.save!
          get(:products, construct_params(id: @po.display_id))
          json_data = JSON.parse(@response.body)
          hardware_id = Account.current.ci_types.hardware.id
          serial_suffix = "#{Time.zone.now.strftime('%s%L')}-#{SecureRandom.hex(4)}"
          add_asset_params = { asset: ({ asset_type_id: json_data['products'][0]['asset_type_id'], assets: ([{ name: json_data['products'][0]['name'], serial_number: "abcd-#{serial_suffix}-a", asset_tag: 'abcd' }, { name: Faker::Name.name, serial_number: "abcd-#{serial_suffix}-b", asset_tag: 'abcd3' }]), type_fields: ({ "product_#{hardware_id}" => @product.id, "vendor_#{hardware_id}" => @vendor.id, "acquisition_date_#{hardware_id}" => ("#{Time.zone.now.strftime('%Y/%m/%d')}"), "asset_state_#{hardware_id}" => '4', "cost_#{hardware_id}" => json_data['products'][0]['cost'] }) }) }
          post(:add_assets, construct_params({ id: @po.display_id, type: 'hardware' }.merge!(add_asset_params)))
          expect(response.status).to be(400)
          expect(JSON.parse(response.body)['errors'][0]['message']).to eql(I18n.t('js_translations.purchase_order.quantity_exceeded'))
          receive_cleanup
        end
      end

      it 'should not add consumable assets if the number of assets is higher than the pending items' do
        setup_add_to_inv_po(25)
        @po.items[0].received = @po.items[0].ordered
        @po.items[0].added_to_inventory = @po.items[0].ordered
        @po.items[0].save!
        @po.status_id = 40
        @po.save!
        consumable_id = Account.current.ci_types.consumable.id
        add_asset_params = { asset: ({ name: Faker::Name.name, asset_tag: 'add_inventory_flow', asset_type_id: @product.ci_type_id, type_fields: ({ "product_#{consumable_id}" => @product.id, "vendor_#{consumable_id}" => @vendor.id, "quantity_#{consumable_id}" => 1 }) }) }
        post(:add_assets, construct_params({ id: @po.display_id, type: 'consumable' }.merge!(add_asset_params)))
        expect(response.status).to be(400)
        expect(JSON.parse(response.body)['errors'][0]['message']).to eql(I18n.t('js_translations.purchase_order.quantity_exceeded'))
        receive_cleanup
      end
    end

    it("po feedback") do
      po_name = Faker::Name.name
      purchase_order = create_purchase_order(po_name, {vendor_id: get_vendor_id})
      purchase_order.status_id = 20
      purchase_order.save!(validate: false)
      params = { :id => purchase_order.display_id, :feedback => ({ :feedback_subject => "[Purchase Order]: ", :feedback_mail_type => "Purchase Order Feedback" }) }
      get(:po_feedback, construct_params(params))
      assert_response(200)
    end

    it('should test move workspace - throws an error for draft ws') do

      workspace = create_workspace(primary: false)
      workspace2 = create_workspace({primary: false, name: 'Test Workspace'})
      purchase_order = create_purchase_order(Faker::Name.name, {workspace_id: workspace.display_id, vendor_id: get_vendor_id})
      purchase_role = create_role(name: Faker::Name.name,
                                  privilege_list: %w[view_purchase_orders
                                                     create_and_edit_purchase_orders])
      User.reset_current
      user = add_test_esm_agent(@account,
                                workspace_info: [
                                  { workspace_id: workspace.display_id,
                                    roles: [{ role_id: purchase_role.id,
                                              scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }, { workspace_id: workspace2.display_id, roles: [{ role_id: purchase_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
                                ])
      login_as(user)
      params = { id: purchase_order.display_id, workspace_id: workspace2.display_id }
      workspace2.state = 0
      workspace2.save!
      put :move_workspace, construct_params(params)
      assert_response(400)
      expect(JSON.parse(@response.body)['errors'].first['message'].eql?('workspace is not active')).to be(true)
    end

    it('add consumable asset to inventory with different workspace po_id which user doesnt have access to') do
      setup_add_to_inv_po(25)
      secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
      Workspace.primary_workspace.make_current
      @po.items[0].received = @po.items[0].ordered
      @po.items[0].save(validate: false)
      @po.status_id = 40
      @po.save(validate: false)
      get(:products, construct_params( id: @po.display_id ))
      assert_response(200)
      @po.workspace_id = secondary_workspace.display_id
      @po.save(validate: false)
      purchase_role = create_role(name: Faker::Name.name, privilege_list: (['view_purchase_orders']))
      workspace_priv = User.current.workspace_privileges.find_or_initialize_by(workspace_id: secondary_workspace.display_id)
      role_hash = { role_id: purchase_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: secondary_workspace.display_id }
      RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: User.current}).call
      workspace_priv.user_id = User.current.id
      workspace_priv.save
      json_data = JSON.parse(@response.body)
      # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      add_asset_params = { asset: ({ name: json_data['products'][0]['name'], asset_type_id: json_data['products'][0]['asset_type_id'], type_fields: ({ product_4: @product.id, vendor_4: @vendor.id, quantity_4: 1 }) }) }
      post :add_assets, construct_params({ id: @po.display_id, type: 'consumable' }.merge!(add_asset_params))
      # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
      response.should be_not_found
      expect(response.status).to be(404)
      receive_cleanup
    end

    def receive_cleanup
      @product&.delete
      @vendor&.delete
      @po&.delete
    end

    # Tests for Device42 integration
    context 'when creating purchase order with Device42 vendor' do
      before do
        @account.enable_itam_powered_from_device42!
        # Mock Device42 vendor response
        vendor_data = {
          'vendor_id' => 123,
          'name' => 'Device42 Test Vendor',
          'account_no' => 'ACC_001',
          'contact_info' => 'test@vendor.com',
          'home_page' => 'D42VendorDotCom'
        }
        allow_any_instance_of(Itam::Services::Cmdb::VendorsReader).to receive(:find).with(123).and_return(vendor_data)
        allow_any_instance_of(Itam::Services::Cmdb::VendorsReader).to receive(:find).with('invalid_vendor').and_return(nil)

        allow_any_instance_of(Itam::Services::Cmdb::HardwareModelsReader).to receive(:find).and_return({ 'hardwares' => [] })
        allow_any_instance_of(Itam::Services::Cmdb::PartModelsReader).to receive(:find).and_return({ 'partmodels' => [] })
        allow_any_instance_of(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:find).and_return({ 'software' => [] })

        hardware_models_response = {
          'hardwares' => [
            {
              'hardware_id' => 113,
              'name' => 'D42 Hardware Model',
              'description' => 'Test hardware model'
            }
          ]
        }
        allow_any_instance_of(Itam::Services::Cmdb::HardwareModelsReader).to receive(:find).with([113]).and_return(hardware_models_response)

        part_models_response = {
          'partmodels' => [
            {
              'partmodel_id' => 123,
              'name' => 'D42 Part Model',
              'description' => 'Test part model'
            }
          ]
        }
        allow_any_instance_of(Itam::Services::Cmdb::PartModelsReader).to receive(:find).with([123]).and_return(part_models_response)

        softwares_response = {
          'software' => [
            {
              'id' => 133,
              'name' => 'D42 Software License',
              'description' => 'Test software license'
            }
          ]
        }
        allow_any_instance_of(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:find).with([133]).and_return(softwares_response)

        allow_any_instance_of(Itam::Services::Cmdb::HardwareModelsReader).to receive(:filter).with(filters: { id: [113] }).and_return(hardware_models_response)
        allow_any_instance_of(Itam::Services::Cmdb::PartModelsReader).to receive(:filter).with(filters: { id: [123] }).and_return(part_models_response)
        allow_any_instance_of(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:filter).with(filters: { id: [133] }).and_return(softwares_response)
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      # Helper methods for common patterns
      def d42_builder
        @d42_builder ||= PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
      end

      def create_purchase_order_with_params(params)
        post(:create, construct_params(params))
      end

      def get_response_data
        parse_response(response.body).deep_symbolize_keys
      end

      def get_created_purchase_order(response_data)
        Pom::PurchaseOrder.find_by(display_id: response_data[:purchase_order][:id])
      end

      def expect_successful_creation_with_vendor(vendor_id)
        assert_response(201)
        response_data = get_response_data
        expect(response_data[:purchase_order][:vendor_id]).to eq(vendor_id)

        purchase_order = get_created_purchase_order(response_data)
        expect(purchase_order.d42_vendor_id).to eq(vendor_id)
        expect(purchase_order.vendor_id).to be_nil
        expect(purchase_order.vendor_name).to eq('Device42 Test Vendor')

        [response_data, purchase_order]
      end

      def expect_single_item_with_type_and_details(purchase_order, item_type, expected_name, expected_id = nil)
        expect(purchase_order.items.count).to eq(1)
        item = purchase_order.items.first
        expect(item.item_type_id).to eq(Pom::PurchaseOrderItem::ITEM_TYPE[item_type])
        expect(item.name).to eq(expected_name)

        if expected_id
          expect(item.item_id).to eq(expected_id)
        else
          expect(item.item_id).to be_nil
        end
      end

      def expect_validation_error(expected_message)
        assert_response(400)
        response_data = get_response_data
        expect(response_data[:errors]).to include(hash_including(message: expected_message))
      end

      def expect_multiple_items_with_details(purchase_order, expected_items)
        expect(purchase_order.items.count).to eq(expected_items.size)
        expected_items.each { |item_specs| validate_item_details(purchase_order, item_specs) }
      end

      def validate_item_details(purchase_order, item_specs)
        item_type, expected_name, expected_id = item_specs
        item = purchase_order.items.find { |i| i.item_type_id == Pom::PurchaseOrderItem::ITEM_TYPE[item_type] }
        expect(item).to be_present, "Expected to find item with type #{item_type}"
        expect(item.name).to eq(expected_name)
        if expected_id
          expect(item.item_id).to eq(expected_id)
        else
          expect(item.item_id).to be_nil
        end
      end

      it 'fails to create purchase order with invalid D42 vendor ID' do
        params = d42_builder.generate_purchase_order(vendor_id: 'invalid_vendor')
        create_purchase_order_with_params(params)
        expect_validation_error('The value provided is of type String.It should be of type Positive Integer')
      end

      it 'fails to create D42 hardware item without item_id' do
        hardware_model_item = d42_builder.generate_hardware_model(
          item_name: 'D42 Hardware Model',
          cost: 1500.0,
          quantity: 1,
          tax: 8.25
        )
        # Remove item_id to simulate missing ID
        hardware_model_item[:item_id] = nil

        params = d42_builder.generate_purchase_order(vendor_id: 123, purchase_items: [hardware_model_item])
        create_purchase_order_with_params(params)
        expect_validation_error('This field cannot be empty')
      end

      it 'fails to create purchase order with invalid D42 item type' do
        invalid_item = {
          name: 'Invalid Item',
          item_type_id: 1, # Invalid item type
          item_id: 12345,
          description: 'This should fail',
          cost: 100.0,
          ordered: 1,
          tax: 0.0,
          account: @account
        }

        params = d42_builder.generate_purchase_order(vendor_id: 123, purchase_items: [invalid_item])
        create_purchase_order_with_params(params)
        expect_validation_error('is not included in the list')
      end

    end

    context 'index with d42 vendor_id filter' do
      before do
        @account.enable_itam_powered_from_device42!
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      def create_d42_purchase_order(vendor_id, name, **options)
        # Reuse cached builder for better performance
        @builder ||= PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
        @builder.create_purchase_order(vendor_id: vendor_id, name: name, **options).build[:purchase_order]
      end

      def filter_and_parse(filter_conditions)
        filter_json = filter_conditions.is_a?(Array) ? filter_conditions.to_json : "[#{filter_conditions.to_json}]"
        get(:index, controller_params(filter: filter_json))
        assert_response(200)
        JSON.parse(@response.body)
      end

      def verify_results(json_data, expected_count: nil, included_ids: [], excluded_ids: [])
        expect(json_data['purchase_orders'].length).to eq(expected_count) if expected_count

        if included_ids.any? || excluded_ids.any?
          returned_ids = json_data['purchase_orders'].map { |po| po['id'] }
          expect(returned_ids).to include(*included_ids) if included_ids.any?
          expect(returned_ids).not_to include(*excluded_ids) if excluded_ids.any?
        end

        json_data
      end

      describe 'filtering functionality' do
        it 'filters by single d42_vendor_id' do
          po1 = create_d42_purchase_order(123, 'PO with vendor 123')
          create_d42_purchase_order(456, 'PO with vendor 456')

          json_data = filter_and_parse({"condition": 'vendor_id', "operator": 'is_in', "value": '123'})
          verify_results(json_data, expected_count: 1)

          expect(json_data['purchase_orders'][0]['id']).to eq(po1.display_id)
          expect(json_data['purchase_orders'][0]['vendor_id']).to eq(123)
        end

        it 'filters by multiple d42_vendor_ids' do
          po1 = create_d42_purchase_order(123, 'PO with vendor 123')
          po2 = create_d42_purchase_order(456, 'PO with vendor 456')
          po3 = create_d42_purchase_order(789, 'PO with vendor 789')

          json_data = filter_and_parse({"condition": 'vendor_id', "operator": 'is_in', "value": '123,456'})
          verify_results(json_data,
                        expected_count: 2,
                        included_ids: [po1.display_id, po2.display_id],
                        excluded_ids: [po3.display_id])
        end

        it 'returns empty result when no purchase orders match d42_vendor_id' do
          create_d42_purchase_order(123, 'PO with vendor 123')
          create_d42_purchase_order(456, 'PO with vendor 456')

          json_data = filter_and_parse({"condition": 'vendor_id', "operator": 'is_in', "value": '999'})
          verify_results(json_data, expected_count: 0)
        end

        it 'handles vendor_id filter when ITAM is enabled (converts to d42_vendor_id)' do
          po1 = create_d42_purchase_order(123, 'PO with d42 vendor 123')
          create_d42_purchase_order(456, 'PO with d42 vendor 456')

          json_data = filter_and_parse({"condition": 'vendor_id', "operator": 'is_in', "value": '123'})
          verify_results(json_data, expected_count: 1)

          expect(json_data['purchase_orders'][0]['id']).to eq(po1.display_id)
        end

        it 'combines d42_vendor_id filter with other filters' do
          po1 = create_d42_purchase_order(123, 'PO with vendor 123', status_id: 30)
          create_d42_purchase_order(123, 'PO with vendor 123', status_id: 20)
          create_d42_purchase_order(456, 'PO with vendor 456', status_id: 30)

          filter_conditions = [
            {"condition": 'vendor_id', "operator": 'is_in', "value": '123'},
            {"condition": 'status_id', "operator": 'is_in', "value": '30'}
          ]

          json_data = filter_and_parse(filter_conditions)
          verify_results(json_data, expected_count: 1)

          expect(json_data['purchase_orders'][0]['id']).to eq(po1.display_id)
        end
      end
    end

    context 'verify d42 purchase order by updating with multiple attributes including vendor_id' do
      before do
        @account.enable_itam_powered_from_device42!
        setup_shared_test_data
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      # Optimized shared setup and helper methods
      def setup_shared_test_data
        @builder = PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
      end

      def create_d42_purchase_order(vendor_id, name, **options)
        @builder.create_purchase_order(vendor_id: vendor_id, name: name, **options).build[:purchase_order]
      end

      def verify_d42_vendor_preservation(purchase_order, expected_vendor_id)
        purchase_order.reload
        expect(purchase_order.d42_vendor_id).to eq(expected_vendor_id)
        expect(purchase_order.vendor_id).to be_nil
      end


      context 'updating D42 purchase orders via controller' do
        let(:vendor_id) { 123 }
        let(:hardware_model_id) { 456 }
        let!(:purchase_order) do
          @builder.create_purchase_order(vendor_id: vendor_id, name: 'D42 PO for Update Test', status_id: 20)
                  .add_hardware_model(hardware_model_id: 100, item_name: 'Initial Hardware', cost: 100.0, quantity: 1, tax: 0.0)
                  .build[:purchase_order]
        end

        def update_purchase_order_and_verify_response(params, expected_status: 200)
          post(:update, construct_params({ id: purchase_order.display_id }.merge(params)))
          assert_response(expected_status)

          return unless expected_status == 200
          response_data = parse_response(response.body).deep_symbolize_keys
          response_data[:purchase_order]
        end

        def verify_d42_vendor_preserved_in_response(po_response_data, expected_vendor_id)
          expect(po_response_data[:vendor_id]).to eq(expected_vendor_id)

          # Verify database state
          purchase_order.reload
          expect(purchase_order.d42_vendor_id).to eq(expected_vendor_id)
          expect(purchase_order.vendor_id).to be_nil
        end

        it 'fails to update purchase order with string value for vendor_id' do
          params = {
            purchase_order: {
              vendor_id: 'invalid_vendor_id'
            }
          }

          update_purchase_order_and_verify_response(params, expected_status: 400)
          expect(response.body).to include('The value provided is of type String.It should be of type Positive Integer')
        end

        it 'fails to update purchase order with a negative value for vendor_id' do
          params = {
            purchase_order: {
              vendor_id: -1
            }
          }

          update_purchase_order_and_verify_response(params, expected_status: 400)
          expect(response.body).to include('It should be of type Positive Integer')
        end

      end

    end

    describe 'GET #inventory_summary' do
      before do
        @account.enable_itam_powered_from_device42!
        setup_shared_test_data
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      def setup_shared_test_data
        @builder = PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
      end

      let(:po_with_inventory) { create_po_with_inventory_items }
      let(:po_with_mixed_items) { create_po_with_mixed_item_types }
      let(:po_without_inventory) { create_po_without_inventory_items }

      context 'successful responses' do
        it 'returns inventory items (hardware_model and part_model) from purchase order' do
          get :inventory_summary, construct_params(id: po_with_inventory.display_id)

          assert_response(200)
          json_data = JSON.parse(response.body)

          expect(json_data).to have_key('inventory')
          expect(json_data['inventory']).to be_an(Array)
          expect(json_data['inventory'].count).to eq(3) # 2 hardware_model + 1 part_model

          # Verify response structure
          inventory_item = json_data['inventory'].first
          expect(inventory_item).to have_key('id')
          expect(inventory_item).to have_key('name')
          expect(inventory_item).to have_key('item_type')

          # Verify only inventory item types are returned
          item_types = json_data['inventory'].map { |item| item['item_type'] }
          expect(item_types).to all(be_in([11, 12])) # hardware_model or part_model
        end

        it 'returns only hardware_model items when PO has only hardware models' do
          po = create_po_with_only_hardware_models
          get :inventory_summary, construct_params(id: po.display_id)

          assert_response(200)
          json_data = JSON.parse(response.body)

          expect(json_data['inventory'].count).to eq(2)
          json_data['inventory'].each do |item|
            expect(item['item_type']).to eq(11) # hardware_model
            expect(item['name']).to start_with('Hardware Model')
          end
        end

        it 'returns only part_model items when PO has only part models' do
          po = create_po_with_only_part_models
          get :inventory_summary, construct_params(id: po.display_id)

          assert_response(200)
          json_data = JSON.parse(response.body)

          expect(json_data['inventory'].count).to eq(2)
          json_data['inventory'].each do |item|
            expect(item['item_type']).to eq(12) # part_model
            expect(item['name']).to start_with('Part Model')
          end
        end

        it 'excludes non-inventory items (product, software, other) from response' do
          get :inventory_summary, construct_params(id: po_with_mixed_items.display_id)

          assert_response(200)
          json_data = JSON.parse(response.body)

          # Should only return inventory items, not product/software/other items
          expect(json_data['inventory'].count).to eq(2) # Only hardware_model and part_model
          item_types = json_data['inventory'].map { |item| item['item_type'] }
          expect(item_types).to contain_exactly(11, 12)
        end

        it 'returns empty array when purchase order has no inventory items' do
          get :inventory_summary, construct_params(id: po_without_inventory.display_id)

          assert_response(200)
          json_data = JSON.parse(response.body)

          expect(json_data['inventory']).to be_empty
        end

        it 'returns correct item details for inventory items' do
          get :inventory_summary, construct_params(id: po_with_inventory.display_id)

          assert_response(200)
          json_data = JSON.parse(response.body)

          # Find a specific hardware model item
          hardware_item = json_data['inventory'].find { |item| item['item_type'] == 11 }
          expect(hardware_item).not_to be_nil
          expect(hardware_item['id']).to be_a(Integer)
          expect(hardware_item['name']).to be_a(String)
          expect(hardware_item['name']).not_to be_empty

          # Find a specific part model item
          part_item = json_data['inventory'].find { |item| item['item_type'] == 12 }
          expect(part_item).not_to be_nil
          expect(part_item['id']).to be_a(Integer)
          expect(part_item['name']).to be_a(String)
          expect(part_item['name']).not_to be_empty
        end
      end

      context 'error handling' do
        it 'returns 404 when purchase order does not exist' do
          get :inventory_summary, construct_params(id: 999999)

          expect(response.status).to eq(404)
        end

        it 'returns 404 when purchase order ID is invalid' do
          get :inventory_summary, construct_params(id: 999999)

          expect(response.status).to eq(404)
        end
      end

      context 'authorization' do
        it 'returns 404 for non-existent purchase order' do
          get :inventory_summary, construct_params(id: 999999)

          expect(response.status).to eq(404)
        end
      end

      private

      def create_po_with_inventory_items
        @builder.create_purchase_order(name: 'PO with Inventory Items', status_id: 20, vendor_id: 1)
                .add_hardware_model(hardware_model_id: 1001, item_name: 'Hardware Model 1', cost: 100.0, quantity: 2, tax: 0.0)
                .add_hardware_model(hardware_model_id: 1002, item_name: 'Hardware Model 2', cost: 150.0, quantity: 1, tax: 0.0)
                .add_part_model(part_model_id: 2001, item_name: 'Part Model 1', cost: 50.0, quantity: 5, tax: 0.0)
                .build[:purchase_order]
      end

      def create_po_with_mixed_item_types
        @builder.create_purchase_order(name: 'PO with Mixed Items', status_id: 20, vendor_id: 1)
                .add_other_item(item_name: 'Product Item', cost: 200.0, quantity: 1, tax: 0.0)
                .add_software_component(software_component_id: 201, item_name: 'Software Item', cost: 300.0, quantity: 1, tax: 0.0)
                .add_other_item(item_name: 'Other Item', cost: 75.0, quantity: 2, tax: 0.0)
                .add_hardware_model(hardware_model_id: 1003, item_name: 'Hardware Model', cost: 120.0, quantity: 1, tax: 0.0)
                .add_part_model(part_model_id: 2002, item_name: 'Part Model', cost: 25.0, quantity: 10, tax: 0.0)
                .build[:purchase_order]
      end

      def create_po_without_inventory_items
        @builder.create_purchase_order(name: 'PO without Inventory Items', status_id: 20, vendor_id: 1)
                .add_other_item(item_name: 'Product Only', cost: 250.0, quantity: 1, tax: 0.0)
                .add_software_component(software_component_id: 202, item_name: 'Software Only', cost: 400.0, quantity: 1, tax: 0.0)
                .add_other_item(item_name: 'Other Only', cost: 80.0, quantity: 3, tax: 0.0)
                .build[:purchase_order]
      end

      def create_po_with_only_hardware_models
        @builder.create_purchase_order(name: 'PO with Only Hardware Models', status_id: 20, vendor_id: 1)
                .add_hardware_model(hardware_model_id: 1004, item_name: 'Hardware Model A', cost: 180.0, quantity: 1, tax: 0.0)
                .add_hardware_model(hardware_model_id: 1005, item_name: 'Hardware Model B', cost: 220.0, quantity: 2, tax: 0.0)
                .build[:purchase_order]
      end

      def create_po_with_only_part_models
        @builder.create_purchase_order(name: 'PO with Only Part Models', status_id: 20, vendor_id: 1)
                .add_part_model(part_model_id: 2003, item_name: 'Part Model X', cost: 30.0, quantity: 8, tax: 0.0)
                .add_part_model(part_model_id: 2004, item_name: 'Part Model Y', cost: 45.0, quantity: 4, tax: 0.0)
                .build[:purchase_order]
      end
    end

    # Test Classification: Happy Scenarios - Testing inventory-based filtering for device_id in index action
    describe 'GET #index with device_id filtering' do
      before do
        @account.enable_itam_powered_from_device42!
        # Mock Device42 vendor response to prevent API calls during serialization
        vendor_data = {
          'vendor_id' => 123,
          'name' => 'Test Vendor',
          'account_no' => 'ACC_001',
          'contact_info' => 'test@vendor.com',
          'home_page' => 'TestVendor.com'
        }
        allow_any_instance_of(Itam::Services::Cmdb::VendorsReader).to receive(:find).and_return(vendor_data)
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      def create_po_with_device(device_id, name, **options)
        @builder ||= PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
        @builder.create_purchase_order(name: name, **options)
                .associate_device(device_id: device_id)
                .build[:purchase_order]
      end

      def get_and_parse(params)
        get(:index, controller_params(params))
        assert_response(200)
        parse_response(response.body).deep_symbolize_keys
      end

      context 'when device_id parameter is provided' do
        it 'returns only purchase orders associated with the specified device' do
          device_id = 123
          po_with_device = create_po_with_device(device_id, 'PO with Device')
          po_without_device = create_purchase_order('PO without Device')

          response_data = get_and_parse(device_id: device_id)
          po_ids = response_data[:purchase_orders].map { |po| po[:id] }

          expect(po_ids).to include(po_with_device.display_id)
          expect(po_ids).not_to include(po_without_device.display_id)
        end
      end
    end

    # Test Classification: Happy Scenarios - Testing inventory-based filtering for part_id in index action
    describe 'GET #index with part_id filtering' do
      before do
        @account.enable_itam_powered_from_device42!
        # Mock Device42 vendor response to prevent API calls during serialization
        vendor_data = {
          'vendor_id' => 123,
          'name' => 'Test Vendor',
          'account_no' => 'ACC_001',
          'contact_info' => 'test@vendor.com',
          'home_page' => 'TestVendor.com'
        }
        allow_any_instance_of(Itam::Services::Cmdb::VendorsReader).to receive(:find).and_return(vendor_data)
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      def create_po_with_part(part_id, name, **options)
        @builder ||= PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
        @builder.create_purchase_order(name: name, **options)
                .associate_part(part_id: part_id)
                .build[:purchase_order]
      end

      def get_and_parse(params)
        get(:index, controller_params(params))
        assert_response(200)
        parse_response(response.body).deep_symbolize_keys
      end

      context 'when part_id parameter is provided' do
        it 'returns only purchase orders associated with the specified part' do
          part_id = 123
          po_with_part = create_po_with_part(part_id, 'PO with Part')
          po_without_part = create_purchase_order('PO without Part')

          response_data = get_and_parse(part_id: part_id)
          po_ids = response_data[:purchase_orders].map { |po| po[:id] }

          expect(po_ids).to include(po_with_part.display_id)
          expect(po_ids).not_to include(po_without_part.display_id)
        end
      end
    end

    # Test Classification: Edge Cases - Testing combined device_id and part_id filtering
    describe 'GET #index with both device_id and part_id' do
      before do
        @account.enable_itam_powered_from_device42!
        # Mock Device42 vendor response to prevent API calls during serialization
        vendor_data = {
          'vendor_id' => 123,
          'name' => 'Test Vendor',
          'account_no' => 'ACC_001',
          'contact_info' => 'test@vendor.com',
          'home_page' => 'TestVendor.com'
        }
        allow_any_instance_of(Itam::Services::Cmdb::VendorsReader).to receive(:find).and_return(vendor_data)
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      def create_po_with_device(device_id, name, **options)
        @builder ||= PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
        @builder.create_purchase_order(name: name, **options)
                .associate_device(device_id: device_id)
                .build[:purchase_order]
      end

      context 'when both device_id and part_id are provided' do
        it 'prioritizes device_id filtering' do
          device_id = 123
          part_id = 1234
          po_with_device = create_po_with_device(device_id, 'PO with Device')

          get(:index, controller_params(device_id: device_id, part_id: part_id))
          assert_response(200)

          response_data = parse_response(response.body).deep_symbolize_keys
          po_ids = response_data[:purchase_orders].map { |po| po[:id] }

          expect(po_ids).to include(po_with_device.display_id)
        end
      end
    end

    # Test Classification: Happy Scenarios - Testing inventory filtering combined with other filters
    describe 'GET #index with device_id and other filters' do
      before do
        @account.enable_itam_powered_from_device42!
        # Mock Device42 vendor response to prevent API calls during serialization
        vendor_data = {
          'vendor_id' => 1234,
          'name' => 'Test Vendor',
          'account_no' => 'ACC_001',
          'contact_info' => 'test@vendor.com',
          'home_page' => 'TestVendor.com'
        }
        allow_any_instance_of(Itam::Services::Cmdb::VendorsReader).to receive(:find).and_return(vendor_data)
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      def create_po_with_device(device_id, name, **options)
        @builder ||= PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
        @builder.create_purchase_order(name: name, **options)
                .associate_device(device_id: device_id)
                .build[:purchase_order]
      end

      context 'when device_id is combined with filter parameter' do
        it 'applies both device_id and vendor filter' do
          device_id = 123
          vendor_id = 1234
          po_matching_both = create_po_with_device(device_id, 'PO matching both', vendor_id: vendor_id)

          filter_json = [
            { 'condition' => 'vendor_id', 'operator' => 'is', 'value' => vendor_id }
          ].to_json

          get(:index, controller_params(device_id: device_id, filter: filter_json))
          assert_response(200)

          response_data = parse_response(response.body).deep_symbolize_keys
          po_ids = response_data[:purchase_orders].map { |po| po[:id] }

          expect(po_ids).to include(po_matching_both.display_id)
        end
      end
    end
  end
end
