require_relative '../../spec_helper'

describe Itil::ProductsController do
  include Cmdb::VendorHelper
  include Cmdb::ProductHelper
  include GroupHelper
  include RolesHelper
  include Cmdb::CmdbTestHelper

  	setup :activate_authlogic

  	before do
			@account.reload
		log_in(@agent)
  	end

	  before_all { RequestStore.clear! }

	let(:vendor){ create_itil_vendor }
	let(:product){ create_itil_product({},vendor.id) }
			
	it 'renders edit vendor form' do 
		get :edit_vendor_form, params: { :product_vendor_id => product.product_vendors.first.id, id: product.id }, :format => 'js'
		response.should render_template "itil/products/_edit_vendor_form" 
	end

	it 'removes vendor' do 
		remove_id = product.product_vendors.first.id
		delete :remove_vendor, params: { :product_vendor_id => remove_id, id: product.id }, :format => 'js'
		response.should render_template "itil/products/_remove_vendor"
		product.product_vendors.find_by(id: remove_id).should eql nil
	end

	it 'updates the product' do 
		post :update_vendor, params: { :product_vendor_id =>product.product_vendors.first.id,:itil_product_vendor_edit=> 
		{   :price => 200,
		 	:warranty_years => 10,
		 	:warranty_months => 10, 
		 	:quantity => 10
		}, :id => product.id }, :format => "js"
		product.product_vendors.first.quantity.should eql 10
		response.should render_template "itil/products/_update_vendor"
	end

	it 'error on update' do
		allow_any_instance_of(Itil::ProductVendor).to receive(:update).and_return(false)
		post :update_vendor, params: { :id => product.id, :product_vendor_id => product.product_vendors.first.id,
			 :itil_product_vendor_edit=> {:price => 200, 
			 							  :warranty_years => 10, 
			 							  :warranty_months => 10, 
			 							  :quantity => 10
			 							  } }, :format => "js"
		product.product_vendors.first.quantity.should_not eql 10
		response.body.should =~ /failure/
	end

	it 'destroys product' do 
		delete :destroy, params: { :id => product.id }
		flash[:notice].should =~ /deleted/
		response.should redirect_to itil_products_path
		@account.itil_products.find_by(id: product.id).should eql nil
	end

	it 'error on destroy' do 
		allow_any_instance_of(Itil::Product).to receive(:destroy).and_return(false)
		delete :destroy, params: { :id => product.id }
		response.should redirect_to itil_products_path
		@account.itil_products.find_by(id: product.id).should_not eql nil
  end

	it 'should update purchase order items' do
		po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
		po_form.save!
		@account.add_features(["purchase_order"])
		vendor = FactoryBot.build(:itil_vendor)
		vendor.save
		po = Pom::PurchaseOrder.new(name: "po_name", po_number: "PO-12", vendor_id: vendor.id, vendor_details: "vendor details", shipping_address: "abc", billing_same_as_shipping: true,
																					currency_code: "USD",
																					account_id: @account.id,
																					status_id: 20,
																					items_attributes: [
																							{
																									name: product.name,
																									item_type_id: 1,
																									item_id: product.id,
																									description: product.name,
																									cost: 77.3,
																									ordered: 2,
																									tax: 10.5
																							}])
		po.user_id = 1
		po.save!
		expect(po.items.first.item_type_id).to   eq(1)
		delete :destroy, params: { :id => product.id }
		po.reload
		expect(po.items.first.item_type_id).to   eq(3)
		@account.remove_features(["purchase_order"])
	ensure
		po_form.destroy!
	end

	it 'renders list of products' do
		product
		get :index
		response.should render_template "itil/products/index"
		response.body.should =~ /#{@account.itil_products.first.name}/
	end

  it 'adds product asset' do
    name = "#{Faker::Lorem.words(number: 2).join}"
    post :add_product_asset, params: { cmdb_config_item: { name: name, level_field_attributes: {}}, id: product.id }, format: 'js'
    config_item = @account.config_items.find_by(name: name)
    expect(response.body).to include("notify('#{I18n.t('cmdb.items.created', ci_name: config_item.name.camelize)}')\;")
    response.should render_template 'itil/products/_add_product_asset'
    config_item.product_name.should eql product.name
    product.assets.first.destroy
  end

  it 'should not add product asset without manage_ci privilege in single workspace mode' do
    name = Faker::Lorem.words(number: 2)
    allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
    allow_any_instance_of(User).to receive(:privileged_workspaces_cache).and_call_original
    allow_any_instance_of(User).to receive(:privileged_workspaces_cache).with(:manage_ci).and_return([3, 4])
    post :add_product_asset, params: { cmdb_config_item: { name: name, level_field_attributes: {}}, id: product.id }, format: 'js'
    expect(response.body).to include("window.toastr.error('#{I18n.t('flash.general.access_denied')}')\;")
    response.should render_template 'itil/products/_add_product_asset'
    expect(@account.config_items.find_by(name: name)).to be_nil
  end

  it 'should not add product asset without manage_ci privilege in multi workspace mode' do
    name = Faker::Lorem.words(number: 2)
    allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
    allow_any_instance_of(User).to receive(:privileged_workspaces_cache).and_call_original
    allow_any_instance_of(User).to receive(:privileged_workspaces_cache).with(:manage_ci).and_return([3, 4])
    post :add_product_asset, params: { cmdb_config_item: { name: name, workspace_id: '10', level_field_attributes: {}}, id: product.id }, format: 'js'
    expect(response.body).to include("window.toastr.error('#{I18n.t('flash.general.access_denied')}')\;")
    response.should render_template 'itil/products/_add_product_asset'
    expect(@account.config_items.find_by(name: name)).to be_nil
  end

	 it 'adds product asset with valid account id when invalid params(account_id) sent' do
		name = "#{Faker::Lorem.words(number: 2).join}"
		post :add_product_asset, params: { cmdb_config_item: { name: name, account_id: @account.id + 1, level_field_attributes: { invalid_params: 'invalid_params' } }, id: product.id }, format: 'js'
		config_item = @account.config_items.find_by(name: name)
		expect(config_item.account_id).to be_eql(@account.id)
		expect(config_item.ci_level_field_values).to be_eql([])
		product.assets.first.destroy
	end

	 it 'loads asset fields with eol field' do # Added for construct fields in  date_only domtype
		 	name = "#{Faker::Lorem.words(number: 2).join}"
		 	ci_type_field = create_ci_type_field(name:name, field_type:"default_end_of_life", column_name:"end_of_life", required:true, col_type:"date_only", ci_type_id:0)
		 	ci_type_field.name = "end_of_life"
		 	ci_type_field.table_name = nil
		 	ci_type_field.save!
		 	get :load_asset_fields, params: { id: product.id }
		 	response.should render_template "itil/products/_add_asset_form"
	 end

	it 'loads asset fields' do 
		get :load_asset_fields, params: { id: product.id }
		response.should render_template "itil/products/_add_asset_form"
		response.body.should =~ /#{I18n.t("cmdb.items.new.display_name")}/
	end

	it 'renders show' do 
		get :show, params: { :id => product.id }
		response.should render_template "itil/products/show"
		response.body.should =~ /#{product.name}/
	end

	it 'paginates product asset' do 
		asset_name = itil_create_product_asset({:id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id}).name
		get :paginate, params: { id: product.id, :page => 1,:filter_name => "active" }
		response.body.should =~ /#{asset_name}/
		product.assets.first.destroy
	end

	it 'paginates product asset - show assets in the respective group[filter]' do 
		new_group = create_group(@account)
		@group_asset_role = create_role({name: Faker::Name.name, privilege_list: ["manage_tickets", "0", "view_ci", "manage_ci", "delete_ci", "manage_configuration_settings", "", "edit_note_own", "0", "0", "view_admin"]})
		group_role_arr = [{ role_id: @group_asset_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
		@new_user = add_agent(@account, {user_roles_attributes: group_role_arr, active: true, group_id: new_group.id})
		asset_name_1 = itil_create_product_asset({:id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id, :group_id => new_group.id}).name
		asset_name_2 = itil_create_product_asset({:id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id, :group_id => new_group.id}).name
		asset_name_3 = itil_create_product_asset({:id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id}).name
		asset_name_4 = itil_create_product_asset({:id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id}).name
		log_in(@new_user)
		get :paginate, params: { id: product.id, :page => 1,:filter_name => "active" }
		# response.body.should =~ /#{asset_name}/
		assigns[:assets].count.should eql 2
		product.assets.first.destroy
	end

	it 'fetches vendor details' do
		get :fetch_vendor_details, params: { :product_id => product.id }
		response.body.should =~ /#{vendor.id}/
	end

	it 'fetches product vendor info' do 
		get :fetch_product_vendor_info, params: { :vendor_id => vendor.id, :product_id => product.id }
		response.body.should =~ /#{product.product_vendors.first.id}/
	end

	it 'render edit page' do 
		get :edit, params: { id: product.id }
		response.should render_template "itil/products/edit"
		response.body.should =~ /#{product.name}/
	end


	describe "creates product and responds in json" do 	
		
		before_all do
			@product_name = "#{Faker::Lorem.words(number: 2).join}"
		end

		it 'success' do
			post :create_product, params: { :cmdb_ci_type_id => @account.ci_types.hardware.id,
								  :itil_product => {
								  	:name => @product_name,
								  	:manufacturer => "#{Faker::Lorem.words(number: 1).join}"
							  } }
			response.body.should =~ /true/
			@account.itil_products.find_by(name: @product_name).should_not be nil
		end

		it 'failure' do
      create_itil_product({name: @product_name}, vendor.id)
			post :create_product, params: { :cmdb_ci_type_id => @account.ci_types.hardware.id,
								  :itil_product => {
								  	:name => @product_name,
								    :manufacturer => "#{Faker::Lorem.words(number: 1).join}"
								  } }
			response.body.should =~ /false/
			@account.itil_products.where(name: @product_name).size.should be 1
		end
	end

	describe 'addind vendor' do	
		it 'adds vendor' do
			post :add_vendor, params: { id: product.id, :format => 'js', :itil_product_vendor =>
				{ 	
					:vendor_id =>vendor.id, 
			  		:price =>2345, 
			  		:warranty_years => 1 , 
			  		:warranty_months =>"", 
			  		:quantity => 10
			  	} }
			response.should render_template "itil/products/_add_vendor"
			product.vendors.find_by(id: vendor.id).should_not be nil
		end

		it 'add vendor fails' do 
			allow_any_instance_of(Itil::ProductVendor).to receive(:valid?).and_return(false)
			post :add_vendor, params: { id: product.id, :itil_product_vendor =>
			{ 	  :vendor_id =>vendor.id, 
			  	  :price =>2345, 
			  	  :warranty_years => 1 , 
			  	  :warranty_months =>"", 
			  	  :quantity => 10
			} }
			product.vendors.find_by(id: vendor.id).should be nil
			response.body.should =~ /failure/
		end
	end

	describe "create and update" do 
		@supported_helpdesk_actions = {:create => [:html], :update => [:html]}

		before_all do
			@cname = 'product'
			@nscname = 'itil_product'
			@path = 'itil/products'
			@identifier = :name
			@scoper = @account.itil_products
			@name = Faker::Lorem.characters(number: 30)
			@update_name = Faker::Lorem.characters(number: 30)
		end

		let (:create_helpdesk_params){ itil_product_create_params(@name) }
		let (:update_helpdesk_params){ itil_product_create_params(@update_name, product.id) }

		it_should_behave_like :HelpdeskControllerMethodsActions,
                :supported_helpdesk_actions => @supported_helpdesk_actions,
                :identifier => @identifier,
                :cname => @cname,
                :scoper => @scoper,
                :nscname => @nscname,
                :path => @path,
                :name => @name
	end

	describe "update product and associated assets" do
		it 'should give error on change of root ci type during update' do
			@nscname = 'itil_product'
			itil_update_params ={:id => product.id, :itil_product => {
				:ci_type_id => @account.ci_types.cloud.id
			}}
			post :update, params: itil_update_params
			response.should render_template "itil/products/edit"
		end 

		describe 'should update product ci' do

			before do
				@account.reload
				Sidekiq::Worker.clear_all
				@asset = itil_create_product_asset({:id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id})
				@nscname = 'itil_product'
			end

			it 'should enqueue worker to update associated assets if opted' do
				prev_job_count = Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count
				itil_update_params ={:id => product.id, :update_ci => "yes", :itil_product => {
					:ci_type_id => @account.ci_types.computer.id
				}}
        post :update, params: itil_update_params
        expect(Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count).to eql(prev_job_count + 1)
				response.should redirect_to "/itil/products/#{product.id}"
			end

			context 'product ci type change' do
				let(:ci) { create_config_item(ci_type_id: Cmdb::CiType.hardware.id, author_type: 'Itil::Probe', requester_id: @account.users.first.id, product_id: product.id) }

				it 'should update associated assets if opted' do
					expect(ci.ci_type_id).to eql(Cmdb::CiType.hardware.id)
					itil_update_params = { id: product.id, update_ci: 'yes', itil_product: { ci_type_id: Cmdb::CiType.computer.id } }
					Sidekiq::Testing.inline! do
						post :update, params: itil_update_params
					end
					expect(ci.reload.ci_type_id).to eql(Cmdb::CiType.computer.id)
					ci.destroy
				end
			end

			it "should not update associated assets if not opted" do
				prev_job_count = Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count
				itil_update_params ={:id => product.id, :update_ci => "no", :itil_product => {
					:ci_type_id => @account.ci_types.computer.id
				}}
				post :update, params: itil_update_params
				expect(Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count).to eql(prev_job_count)
				response.should redirect_to "/itil/products/#{product.id}"
			end
		end
	end

	describe '#vendors' do 
		it "should list the vendors" do 
			get :vendors, :format => 'html', params: { :id => product.id, :product_vendor_id => product.product_vendors.first.id }
			expect(response).to be_successful
			response.should render_template 'itil/products/_vendors'
		end
	end

	describe '#assets' do 
		it "should list the associated assets for the given product" do 
			get :assets, :format => 'html', params: { :id => product.id }
			expect(response).to be_successful
			response.should render_template 'itil/products/_assets'
		end
	end

	describe 'show update and display assets based on the agent scope' do

		before do
			@account.reload
			Sidekiq::Worker.clear_all
			@asset = itil_create_product_asset({:id => product.id, :category_id => product.category_id, :ci_type_id => product.ci_type_id})
			@nscname = 'itil_product'
			new_group = create_group(@account)
			@global_asset_role = create_role({:name => Faker::Name.name, :privilege_list =>["manage_tickets", "0", "view_ci", "manage_ci", "delete_ci", "manage_configuration_settings", "", "edit_note_own", "0", "0", "view_admin"], :modules_scope =>{"tickets_scope"=>"0", "cmdb_scope"=>"12"}})
			@group_asset_role = create_role({:name => Faker::Name.name, :privilege_list =>["manage_tickets", "0", "view_ci", "manage_ci", "delete_ci", "manage_configuration_settings", "", "edit_note_own", "0", "0", "view_admin"], :modules_scope =>{"tickets_scope"=>"0", "cmdb_scope"=>"13"}})
			@new_user = add_agent( @account, {role_ids: [@group_asset_role.id], active: true, group_id: new_group.id, workspace_info: [
                { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @group_asset_role.id, role_type: 2  }] },
				{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @group_asset_role.id, role_type: 2  }] }
              ]})
			@new_global_user = add_agent( @account, {role_ids: [@global_asset_role.id], active: true, group_id: new_group.id, workspace_info: [
                { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @group_asset_role.id, role_type: 2  }] },
				{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: @group_asset_role.id, role_type: 2  }] }
              ]})
		end

		it "should not update associated assets if the agent has group scope" do
			prev_job_count = Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count
			log_in(@new_user)
			itil_update_params ={:id => product.id, :update_ci => "no", :itil_product => {
				:ci_type_id => @account.ci_types.computer.id
			}}
			post :update, params: itil_update_params
			expect(Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count).to eql(prev_job_count)
			response.should redirect_to "/itil/products/#{product.id}"
		end

		it "should  update associated assets if the agent has global scope and has opted to change" do
			prev_job_count = Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count
			log_in(@new_global_user)
			itil_update_params ={:id => product.id, :update_ci => "yes", :itil_product => {
				:ci_type_id => @account.ci_types.computer.id
			}}
			post :update, params: itil_update_params
			expect(Sidekiq::Queues.jobs_by_queue['lightweight_medium'].count).to eql(prev_job_count + 1)
			response.should redirect_to "/itil/products/#{product.id}"
		end
		
		it "should list the associated assets for the given product only if it is in his/her group" do 
			log_in(@new_user)
			get :assets, :format => 'html', params: { :id => product.id }
			expect(response).to be_successful
			response.should render_template 'itil/products/_assets'
		end
	end   
end

#delete_attachment dead code
