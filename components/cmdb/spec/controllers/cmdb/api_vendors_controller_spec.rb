require_relative '../../spec_helper'
require_relative 'shared_examples_vendor_controller_spec.rb'
module Cmdb
  RSpec.describe ApiVendorsController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    include(Cmdb::ApiVendorsTestHelper)
    include(JsonPattern)
    include Cmdb::ProductHelper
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
      5.times { create_itil_vendor }
      @@before_all_run = true
    end
    include_examples 'vendor index action'
    it("index with link header") do
      per_page = (Account.current.itil_vendors.count - 1)
      get(:index, controller_params(:per_page => per_page))
      assert_response(200)
      expect((JSON.parse(response.body)["vendors"].count == per_page)).to(be_truthy)
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/vendors?per_page=#{per_page}&page=2>; rel=\"next\""))
      get(:index, controller_params(:per_page => per_page, :page => 2))
      assert_response(200)
      expect((JSON.parse(response.body)["vendors"].count == 1)).to(be_truthy)
      expect(response.headers["Link"]).to(be_nil)
    end
    it("create vendor") do
      params = { :name => Faker::Lorem.characters(number: 10), :description => Faker::Lorem.paragraph, :address_attributes => ({ :zip => "12345" }) }
      post(:create, construct_params(params))
      assert_response(201)
      match_json(vendor_pattern(Account.current.itil_vendors.last))
    end
    it("create vendor with existing name") do
      existing_vendor = (Account.current.itil_vendors.first or create_itil_vendor)
      params = { :name => existing_vendor.name, :description => Faker::Lorem.paragraph, :address_attributes => ({ :zip => "12345" }) }
      post(:create, construct_params(params))
      assert_response(409)
      match_json([bad_request_error_pattern("name", :"has already been taken")])
    end
    it("create with name more than 255 chars") do
      post(:create, construct_params(:name => ("a" * 260)))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :too_long_too_short, :current_count => 260, :element_type => "characters", :max_count => 255, :min_count => 1)])
    end
    it("create vendor with all fields") do
      user = User.first
      params = { :name => Faker::Lorem.characters(number: 10), :description => Faker::Lorem.paragraph, :primary_contact_id => user.id, :contact_name => Faker::Lorem.characters(number: 10), :email => Faker::Internet.email, :phone => Faker::PhoneNumber.phone_number, :mobile => Faker::PhoneNumber.cell_phone, :address => ({ :line1 => Faker::Lorem.words(number: 2).join, :country => Faker::Lorem.words(number: 2).join, :state => Faker::Lorem.words(number: 2).join, :city => Faker::Lorem.words(number: 2).join, :zipcode => "12345" }) }
      post(:create, construct_params(params))
      assert_response(201)
      match_json(vendor_pattern(Account.current.itil_vendors.last))
    end
    it("create with invalid contact details") do
      post(:create, construct_params(:name => ("#{Faker::Lorem.words(number: 1).join}"), :email => "invalid_email", :contact_name => ("a" * (Cmdb::VendorConstants::MAX_LENGTH_CONTACT_NAME + 1)), :phone => ("a" * (ApiConstants::MAX_LENGTH_STRING + 1)), :mobile => ("b" * (ApiConstants::MAX_LENGTH_STRING + 1))))
      assert_response(400)
      match_json([bad_request_error_pattern(:email, :invalid_format, :accepted => "valid email address"), bad_request_error_pattern(:contact_name, :too_long, :element_type => "characters", :current_count => (Cmdb::VendorConstants::MAX_LENGTH_CONTACT_NAME + 1), :max_count => (Cmdb::VendorConstants::MAX_LENGTH_CONTACT_NAME)), bad_request_error_pattern(:phone, :too_long, :element_type => "characters", :current_count => (ApiConstants::MAX_LENGTH_STRING + 1), :max_count => (ApiConstants::MAX_LENGTH_STRING)), bad_request_error_pattern(:mobile, :too_long, :element_type => "characters", :current_count => (ApiConstants::MAX_LENGTH_STRING + 1), :max_count => (ApiConstants::MAX_LENGTH_STRING))])
    end
    it("restrict vendor creation without name") do
      params = { :name => "", :description => Faker::Lorem.paragraph }
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :blank)])
    end
    it("show vendor") do
      vendor = Account.current.itil_vendors.first
      get(:show, construct_params(:id => vendor.id))
      assert_response(200)
      match_json(vendor_pattern(vendor))
    end
    it("handle show request for missing vendor") do
      get(:show, construct_params(:id => 2000))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it("handle show request for invalid vendor id") do
      get(:show, construct_params(:id => Faker::Lorem.words(number: 2).join))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it("name update for vendor") do
      vendor = create_itil_vendor
      params = { :id => vendor.id, :name => Faker::Lorem.words(number: 2).join }
      put(:update, construct_params(params))
      updated_vendor = Account.current.itil_vendors.find_by(:id => vendor.id)
      (updated_vendor.name == params[:name])
      match_json(vendor_pattern(updated_vendor))
      assert_response(200)
    end
    it("contact update for vendor") do
      contact_name = Faker::Lorem.characters(number: 10)
      vendor = create_itil_vendor
      params = { :id => vendor.id, :contact_name => contact_name }
      put(:update, construct_params(params))
      updated_vendor = Account.current.itil_vendors.find_by(:id => vendor.id)
      match_json(vendor_pattern(updated_vendor))
      assert_response(200)
    end
    it("address update for vendor") do
      vendor = create_itil_vendor
      params = { :id => vendor.id, :address => ({ :line1 => Faker::Lorem.words(number: 2).join }) }
      put(:update, construct_params(params))
      updated_vendor = Account.current.itil_vendors.find_by(:id => vendor.id)
      match_json(vendor_pattern(updated_vendor))
      assert_response(200)
    end
    it("update for invalid vendor") do
      params = { :id => -1, :name => Faker::Lorem.words(number: 2).join }
      put(:update, construct_params(params))
      assert_response(404)
    end
    it("update vendor with invalid request") do
      vendor = create_itil_vendor
      params = { :id => vendor.id, :state => Faker::Lorem.words(number: 2).join }
      put(:update, construct_params(params))
      assert_response(400)
    end
    it("invalid name update for vendor") do
      vendor = create_itil_vendor
      params = { :id => vendor.id, :name => nil }
      put(:update, construct_params(params))
      assert_response(400)
    end
    it("update name with integer for vendor") do
      vendor = create_itil_vendor
      params = { :id => vendor.id, :name => -1 }
      put(:update, construct_params(params))
      assert_response(400)
    end
    it("destroy") do
      vendor = create_itil_vendor
      delete(:destroy, construct_params(:id => vendor.id))
      assert_response(204)
      expect(Account.current.itil_vendors.find_by(:id => vendor.id).nil?).to(eq(true))
    end
    it("destroy with invalid id") do
      delete(:destroy, construct_params(:id => 2000))
      assert_response(404)
    end
    it("destroy with po associated") do
      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!
      @account.add_features(["purchase_order"])
      vendor = create_itil_vendor
      user = User.first
      po = Pom::PurchaseOrder.create(name: 'po_name', po_number: 'PO-123', vendor_id: vendor.id, vendor_details: 'vendor details', shipping_address: 'abc', billing_same_as_shipping: true, user_id: user.id)
      allow_any_instance_of(Itil::Vendor).to(receive(:purchase_orders).and_return(([] << po)))
      delete(:destroy, construct_params(:id => vendor.id))
      assert_response(400)
      response_data = parse_response(response.body).deep_symbolize_keys
      expect("Cannot delete vendor #{vendor.name} when Purchase Orders are associated").to(eq(response_data[:errors][0][:message]))
      @account.remove_features(["purchase_order"])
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
    it("search with invalid pagination params") do
      controller.instance_variable_set(:@private_api, true)
      get(:search, controller_params(:q => "apple", :per_page => "invalid", :page => "invalid"))
      match_json([bad_request_error_pattern("page", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :invalid_value), bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100, :code => :invalid_value)])
      assert_response(400)
    end
    it("search for pagination") do
      controller.instance_variable_set(:@private_api, true)
      vendors_arr = []
      2.times { (vendors_arr << create_itil_vendor) }
      search_term = vendors_arr[0].name
      vendors_arr[1].update_attribute(:name, (search_term + "_#{Time.now.to_i}"))
      per_page = 1
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:new) do |arg|
        expect(arg.params.size).to(eq(1))
      end
      allow_any_instance_of(Search::V2::QueryHandler).to(receive(:query_results).and_return(Itil::Vendor.where(['name LIKE (?) ', "#{search_term}%"]).limit(per_page)))
      get(:search, controller_params(:q => search_term, :per_page => per_page))
      expect((JSON.parse(response.body)["vendors"].count == per_page)).to(be_truthy)
      assert_response(200)
    end
    it 'should create vendor with created_at' do
      created_at = 2.days.ago.to_datetime
      request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
      name = Faker::Lorem.characters(number: 10)
      params = { name: name, created_at: created_at, description: Faker::Lorem.paragraph, address_attributes: ({ zip: '12345' }) }
      post(:create, construct_params(params))
      assert_response(201)
      vendor = Account.current.itil_vendors.reload.find_by(name: name)
      match_json(vendor_pattern(vendor))
      expect(vendor.created_at.to_i).to eq(created_at.to_i)
    end
    it 'should not create vendor with created_at' do
      created_at = 2.days.ago.to_datetime
      name = Faker::Lorem.characters(number: 10)
      params = { name: name, created_at: created_at, description: Faker::Lorem.paragraph, address_attributes: ({ zip: '12345' }) }
      post(:create, construct_params(params))
      assert_response(400)
      vendor = Account.current.itil_vendors.reload.find_by(name: name)
      expect(vendor).to be_nil
      error = JSON.parse(response.body)['errors'].first
      expect(error['field']).to eq('created_at')
      expect(error['message']).to eq('Unexpected/invalid field in request')
    end

    describe 'list' do
      it 'returns vendors list' do
        get(:list, controller_params({}))
        assert_response(200)
        vendors = JSON.parse(response.body)['vendors']
        expect(vendors).to be_an(Array)
        expect(vendors.length).to be <= ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
      end

      it 'filters vendors by product_id' do
        product = create_itil_product(ci_type_id: @account.ci_types.computer.id)
        vendor = create_itil_vendor(product.id)
        get(:list, controller_params(product_id: product.id))
        assert_response(200)
        vendors = JSON.parse(response.body)['vendors']
        expect(vendors.length).to eq(1)
        expect(vendors.first['id']).to eq(vendor.id)
      end

      it 'returns empty response when product_id id 0' do
        get(:list, controller_params(product_id: 0))
        assert_response(200)
        vendors = JSON.parse(response.body)['vendors']
        expect(vendors.length).to eq(0)
      end

      it 'excludes vendors by vendor ids' do
        vendor_to_include = create_itil_vendor
        vendor_to_exclude = create_itil_vendor
        get(:list, controller_params(exclude_vendors: "#{vendor_to_exclude.id}"))
        assert_response(200)
        vendors = JSON.parse(response.body)['vendors']
        vendor_ids = vendors.map { |v| v['id'] }
        expect(vendor_ids).not_to include(vendor_to_exclude.id)
        expect(vendor_ids).to include(vendor_to_include.id)
      end

      it 'searches vendors by name' do
        # Partial query must not match other rows; Lorem.word[0..3] collides once many vendors exist (common_setup only clears once).
        token = SecureRandom.hex(8)
        unique_name = "#{token}_vendor"
        vendor = create_itil_vendor(nil, {name: unique_name})
        get(:list, controller_params(q: token[0..3]))
        assert_response(200)
        vendors = JSON.parse(response.body)['vendors']
        expect(vendors.length).to eq(1)
        expect(vendors.first['id']).to eq(vendor.id)
      end
    end
  end
end
