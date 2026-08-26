require_relative '../../spec_helper'

module Cmdb
  RSpec.describe ApiProductVendorsController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    include(JsonPattern)
    include(Cmdb::ApiProductsTestHelper)
    before do
      setup
      common_setup
    end
    def common_setup
      @test_vendor = FactoryBot.build(:itil_vendor)
      @test_vendor.save
      @test_product = create_itil_product({}, @test_vendor.id)
    end
    it("index") do
      get(:index, controller_params(:product_id => @test_product.id, :vendor_id => @test_vendor.id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      product_vendors = Account.current.itil_product_vendors.where(:product_id => @test_product.id, :vendor_id => @test_vendor.id)
      expect(json_data["product_vendors"].length).to(eq(product_vendors.length))
    end
    it("index no params") do
      get(:index, controller_params)
      assert_response(200)
      json_data = JSON.parse(@response.body)
      product_vendors = Account.current.itil_product_vendors.all
      expect(json_data["product_vendors"].length).to(eq(product_vendors.length))
    end
    it("index only product id param") do
      get(:index, controller_params(:product_id => @test_product.id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      product_vendors = Account.current.itil_product_vendors.where(:product_id => @test_product.id)
      expect(json_data['product_vendors'].length).to(eq(product_vendors.length))
      json_data['product_vendors'].each do |product_vendor|
        expect(product_vendor.keys).to contain_exactly('price', 'product_id', 'quantity', 'vendor_id', 'warranty')
      end
    end
    it("index only vendor id param") do
      get(:index, controller_params(:vendor_id => @test_vendor.id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      product_vendors = Account.current.itil_product_vendors.where(:vendor_id => @test_vendor.id)
      expect(json_data['product_vendors'].length).to(eq(product_vendors.length))
      json_data['product_vendors'].each do |product_vendor|
        expect(product_vendor.keys).to contain_exactly('price', 'product_id', 'quantity', 'vendor_id', 'warranty')
      end
    end
    it("index invalid params") do
      get(:index, controller_params(:randomstring => 1))
      assert_response(400)
      json_data = JSON.parse(@response.body)
      expect("Unexpected/invalid field in request").to(eq(json_data["errors"][0]["message"]))
    end
    it("index pagination") do
      get(:index, controller_params(:per_page => 1, :page => 1))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["product_vendors"].length).to(eq(1))
    end
    it("index pagination invalid params") do
      get(:index, controller_params(:page => "invalid", :per_page => "invalid"))
      assert_response(400)
    end

    it('index with custom agent having view_ci role') do
      view_ci_role = create_role(name: Faker::Name.name, privilege_list: (['view_ci']))
      view_ci_agent = add_test_agent(@account, role: view_ci_role.id)
      create_session(view_ci_agent)
      get(:index, controller_params(product_id: @test_product.id, vendor_id: @test_vendor.id))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      product_vendors = Account.current.itil_product_vendors.where(product_id: @test_product.id, vendor_id: @test_vendor.id)
      expect(json_data['product_vendors'].length).to(eq(product_vendors.length))
    end

    it('should return 403 with custom agent who is not having view_ci role') do
      non_view_ci_role = create_role(name: Faker::Name.name, privilege_list: (['manage_tickets']))
      non_view_ci_agent = add_test_agent(@account, role: non_view_ci_role.id)
      create_session(non_view_ci_agent)
      get(:index, controller_params(product_id: @test_product.id, vendor_id: @test_vendor.id))
      assert_response(403)
    end

    after do
      Account.current.itil_products.delete_all
      Account.current.itil_vendors.delete_all
      Account.current.purchase_orders.delete_all
    end
  end
end
