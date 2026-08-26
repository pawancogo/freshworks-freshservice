# frozen_string_literal: true
require_relative '../../spec_helper'
describe Itil::VendorsController do
  include Cmdb::ProductHelper
  include Cmdb::VendorHelper
  include Cmdb::CmdbTestHelper
  include GroupHelper
  include WorkspaceHelper
  include WorkspacesHelper

  setup :activate_authlogic
  let(:product) { create_itil_product }
  let(:vendor) { create_itil_vendor(product.id) }

  before do
    @account.reload
    log_in(@agent)
  end

  describe '#vendor create' do
    it 'create new vendor with custom fields' do
      add_custom_fields

      vendor_name = Faker::Name.name
      expected_choice = dropdown_choices.first[:value]

      post :create,  params: { itil_vendor:{
          name: vendor_name, description: Faker::Lorem.words(number: 10).join(' '),
          contact_name: @agent.name, custom_field: {
              cf_custom_text: Faker::Name.name,
              cf_custom_paragraph: Faker::Lorem.paragraph,
              cf_custom_big_number: Faker::PhoneNumber.phone_number,
              cf_custom_date: Time.zone.today,
              cf_custom_decimal: 99.99,
              cf_custom_checkbox: 1,
              cf_custom_dropdown: '1'
          }
      }}, format: 'json'
      response.body.should =~ /#{vendor_name}/
      response.status.should eql(200)
      actual_choice = assigns(:vendor).custom_fields['custom_dropdown']
      expect(expected_choice).to eql(actual_choice)
    end

		it "should render new page in html format" do 
			get :new, format: 'html'
			response.should render_template "itil/vendors/_vendor_form"
			response.status.should eql(200)
		end

		it "show should response in html format and list page true" do 
			post :create,  params: { itil_vendor:{
				name: Faker::Name.name, description: "#{Faker::Lorem.words(number: 10).join(" ")}",
				contact_name: @agent.name
			}, from_list: "true" }, format: "html"
			response.status.should eql(200)
			response.should render_template "itil/vendors/_vendors"
		end

    it "create should vendor with all contact fields" do
      vendor_name = Faker::Name.name
      phone_number = Faker::PhoneNumber.phone_number
      mobile_number = Faker::PhoneNumber.cell_phone
      post :create,  params: { itil_vendor: { name: vendor_name, description: "#{Faker::Lorem.words(number: 10).join(" ")}", contact_name: @agent.name, email: @agent.email, phone: phone_number, mobile: mobile_number } }, format: "json"
      expect(response).to be_successful
      response_json = JSON.parse(response.body)['item']['vendor']
      expect(response_json['name']).to eql(vendor_name)
      expect(response_json['contact_name']).to eql(@agent.name)
      expect(response_json['email']).to eql(@agent.email)
      expect(response_json['phone']).to eql(phone_number)
      expect(response_json['mobile']).to eql(mobile_number)
    end

    it 'should sanitize the vendor name field' do
      faker_name = Faker::Name.name
      vendor_name = faker_name + "\u0000Test"
      phone_number = Faker::PhoneNumber.phone_number
      mobile_number = Faker::PhoneNumber.cell_phone
      post :create,  params: { itil_vendor: { name: vendor_name, description: "#{Faker::Lorem.words(number: 10).join(" ")}", contact_name: @agent.name, email: @agent.email, phone: phone_number, mobile: mobile_number } }, format: 'json'
      expect(response).to be_successful
      response_json = JSON.parse(response.body)['item']['vendor']
      expect(response_json['name']).to eql(faker_name + 'Test')
    end

		it "should validate for duplicate vendor creation" do
			vendor_name = Faker::Name.name

			post :create, params: { itil_vendor:{	name: vendor_name, description: "#{Faker::Lorem.words(number: 10).join(" ")}", contact_name: @agent.name } }, format: "json"
			# create another vendor with same name
			post :create, params: { itil_vendor:{ name: vendor_name, description: "#{Faker::Lorem.words(number: 10).join(" ")}", contact_name: @agent.name } }, format: "json"

			response.body.should =~ /"name_uniq_error"/
			response.status.should eql(400)
    end

    it "should not create a dummy address when address is not given" do
			vendor_name = Faker::Name.name

      post :create, params: { itil_vendor: { name: vendor_name, address_attributes: {address1: "", country: "", state: "", city: "", zip: ""}} }, format: "json"

			response.status.should eql(200)
			response_json = JSON.parse(response.body)['item']['vendor']
      current_vendor = Itil::Vendor.find_by(name: response_json['name'])
      current_vendor.address.should be nil
		end
	end

  describe '#vendor update' do
    it 'edit vendor with custom fields' do
      add_custom_fields

      vendor_name_updated = Faker::Name.name
      expected_choice = dropdown_choices.first[:value]

      put :update, params: { id: vendor.id, itil_vendor:{
          name: vendor_name_updated, description: Faker::Lorem.words(number: 10).join(' '),
          contact_name: @agent.name, custom_field: {
              cf_custom_text: Faker::Name.name,
              cf_custom_paragraph: Faker::Lorem.paragraph,
              cf_custom_big_number: 8888,
              cf_custom_date: Time.zone.today,
              cf_custom_decimal: 88.88,
              cf_custom_checkbox: 0,
              cf_custom_dropdown: '1'
          }
      }}, format: :html
			response.body.should include(ERB::Util.html_escape(vendor_name_updated))
			response.status.should eql(200)
      actual_choice = assigns(:vendor).custom_fields['custom_dropdown']
      expect(expected_choice).to eql(actual_choice)
    end

    it "should update with all contact fields" do
      contact_name = Faker::Name.name
      email = Faker::Internet.email
      phone_number = Faker::PhoneNumber.phone_number
      mobile_number = Faker::PhoneNumber.cell_phone
      put :update, params: { id: vendor.id, itil_vendor:{ contact_name: contact_name, email: email, phone: phone_number, mobile: mobile_number }}
      expect(response).to be_successful
      updated_vendor = Itil::Vendor.find(vendor.id)
      expect(updated_vendor.contact_name).to eql(contact_name)
      expect(updated_vendor.email).to eql(email)
      expect(updated_vendor.phone).to eql(phone_number)
      expect(updated_vendor.mobile).to eql(mobile_number)
    end

		it "should render edit page in html format" do 
			get :edit, params: { id: vendor.id }, format: 'html'
			response.should render_template "itil/vendors/_vendor_form"
			response.status.should eql(200)
		end

		it "show should response in html format and list page true" do 
			put :update, params: { id: vendor.id, itil_vendor:{
				name: Faker::Name.name, description: "#{Faker::Lorem.words(number: 10).join(" ")}",
				update_from: "list"
			} }
			response.status.should eql(200)
    end

    it "should not update with dummy address when no address is given" do
			vendor_name_updated = Faker::Name.name
			new_vendor = FactoryBot.build(:itil_vendor,
																		 name: "#{Faker::Lorem.characters(number: 30)}",
																		 description: "#{Faker::Lorem.words(number: 10).join(" ")}",
																		 contact_name: @agent.name,
																		 email: @agent.email,
																		 phone: @agent.phone,
																		 mobile: @agent.mobile,
																		 account_id: @account.id)
			new_vendor.save
			put :update, params: { id: new_vendor.id, itil_vendor: {
				name: vendor_name_updated,
				address_attributes: {address1: '', country: '', state: '', city: '', zip: ''}
			} }
			new_vendor.reload.address.should be nil
		end
  end

	it "renders list of vendors" do
		create_itil_vendor(product.id)
		get :index
		response.should render_template "itil/vendors/index"
		response.body.should =~ /#{@account.itil_vendors.first.name}/
	end

	it "renders show page" do
		get :show, params: { :id => vendor.id }
		response.should render_template "itil/vendors/show"
		response.body.should =~ /#{vendor.name}/
	end

	describe "contracts rendering based on feature presence" do
		it 'should not display contracts when contract feature is not present' do
			contract = create_contract({ vendor_id: vendor.id, current_data_attributes: {} })
			@account.reload.features.contract.destroy
			get :show, params: { id: vendor.id }
			expect(response).to be_successful
			expect(response.body).not_to include(contract.name)
		ensure
			@account.reload.features.contract.create
			contract.destroy
		end

		it 'should display contracts when contract feature is enabled' do
			@account.reload.features.contract.create if !@account.features_included?(:contract)
			contract = create_contract({ vendor_id: vendor.id, current_data_attributes: {} })
			get :show, params: { id: vendor.id }
			expect(response).to be_successful
			expect(response.body).to include(contract.name)
		ensure
			contract.destroy
		end

		it 'should display contracts only from active workspace' do
			@account.reload.features.contract.create if !@account.features_included?(:contract)
			archived_workspace = create_workspaces({ state: Workspace::WORKSPACE_STATE[:active] })
			contract = create_contract({ vendor_id: vendor.id, current_data_attributes: {}, workspace_id: archived_workspace.display_id})
			archived_workspace.update(state: Workspace::WORKSPACE_STATE[:archive])
			get :show, params: { id: vendor.id }
			expect(response).to be_successful
			expect(response.body).not_to include(contract.name)
		ensure
			contract.destroy
		end
	end

  it 'should list contracts in vendor show page' do
    vendor_id = vendor.id
    Cmdb::Contract.delete_all
    start_date = Time.now
    end_date = Time.now + 2.months
    contracts = []
    5.times do |i|
      contracts[i] = create_contract({ vendor_id: vendor_id, current_data_attributes:  { cost: 300, start_date: start_date, end_date: end_date}})
      create_renewal({contract_id: contracts[i].id, requester_id: contracts[i].requester_id, approver_id: @agent.id, renewal_type: Contract::ContractConstants::RENEWAL_TYPE_TOKEN_OPTIONS[:renewal], cost: 3000 , start_date: end_date, end_date: (end_date + 1.year)})
    end
    expected_result = contracts.map(&:name)
    get :show, params: { id: vendor_id }
    actual_result = assigns(:contracts).map(&:name)
    expect(expected_result).to eql(actual_result)
  end

	it "removes the product" do
		product_vendors_id = vendor.product_vendors.first.id
		delete :remove_product, params: { :id => vendor.id, :product_vendor_id => vendor.product_vendors.first.id }
		response.should render_template "itil/vendors/_remove_product"
		vendor.product_vendors.find_by(id: product_vendors_id).should eql nil
	end

	it "renders edit product page" do
		get :edit_product_form, params: { :id => vendor.id, :product_vendor_id => vendor.product_vendors.first.id }, :format => "html"
		response.should render_template "itil/vendors/_edit_product_form"
	end

	it 'adds the product to vendor' do
		post :add_product, params: { :id => vendor.id, :itil_product_vendor => {:product_id =>product.id, :price => 111, :warranty_years => 5, :warranty_months => 5, :quantity => 23} }, :format => "js"
		vendor.products.find_by(id: product.id).should_not be nil
		response.should render_template "itil/vendors/_add_product"
	end

	it 'error on adding product' do
		new_product = create_itil_product
		allow_any_instance_of(Itil::ProductVendor).to receive(:create).and_return(:false)
		post :add_product, params: { :id => vendor.id, :itil_proudct_vendor => {:product_id =>new_product.id, :price => 111, :warranty_years => 5, :warranty_months => 5, :quantity => 23}}, :format => "js"
		vendor.products.find_by(id: new_product.id).should be nil
		response.body.should =~ /failure/
	end

	it 'updates the product' do
		post :update_product, params: { :id => vendor.id, :product_vendor_id => vendor.product_vendors.first.id,:itil_product_vendor_edit=> {:price => 200, :warranty_years => 10, :warranty_months => 10, :quantity => 10} }, :format => "js"
		vendor.product_vendors.first.quantity.should eql 10
		response.should render_template "itil/vendors/_update_product"
	end

	it 'error on update' do
		allow_any_instance_of(Itil::ProductVendor).to receive(:update).and_return(false)
		post :update_product, params: { :id => vendor.id, :product_vendor_id => vendor.product_vendors.first.id,:itil_product_vendor_edit=> {:price => 200, :warranty_years => 10, :warranty_months => 10, :quantity => 10}}, :format => "js"
		vendor.product_vendors.first.quantity.should_not eql 10
		response.body.should =~ /failure/
	end

	it 'destroys vendor' do
		delete :destroy, params: { :id => vendor.id, :from_page => "index" }
		response.status.should eql(200)
		@account.itil_vendors.find_by(id: vendor.id).should eql nil
	end

	it 'error on destroy' do
		allow_any_instance_of(Itil::Vendor).to receive(:destroy).and_return(false)
		delete :destroy, params: { :id => vendor.id }, format: "json"
		response.status.should eql(400)
		@account.itil_vendors.find_by(id: vendor.id).should_not eql nil
	end

	it 'from_page is not equal to index in destroy'do
		delete :destroy, params: { id: vendor.id }
		response.status.should eql(302)
	end 

	it 'error on destroy response in html format' do
		allow_any_instance_of(Itil::Vendor).to receive(:destroy).and_return(false)
		error_test = ActiveModel::Errors.new(vendor).tap {|e| e.add(:base,"Cannot delete vendor test when Assets are associated")}
		allow_any_instance_of(Itil::Vendor).to receive(:errors).and_return(error_test)
		delete :destroy, params: { id: vendor.id }, format: "html"
		response.status.should eql(302)
  end

  it 'error on destroy if purchase order is associated' do
  	po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
  	po_form.save!
    @account.add_features(["purchase_order"])
		po = Pom::PurchaseOrder.create(name: "po_name", po_number: "PO-123", vendor_id: vendor.id, vendor_details: "vendor details", shipping_address: "abc", billing_same_as_shipping: true)
		allow_any_instance_of(Itil::Vendor).to receive(:purchase_orders).and_return([] << po)
		delete :destroy, params: { id: vendor.id }
		response.status.should eql(302)
		Pom::PurchaseOrder.destroy_all
    @account.remove_features(["purchase_order"])
  ensure
  	po_form.destroy!
  end
end
