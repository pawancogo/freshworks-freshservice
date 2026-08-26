require_relative '../../spec_helper'

describe Cmdb::ComponentsController do
	include Cmdb::CmdbTestHelper
	include Cmdb::ProductHelper
	include Cmdb::RedisClearHelper
	include WorkspacesHelper

	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
		@account.reload
		login_admin
	end

	let(:config_item) { create_config_item(:ci_type_id => @account.ci_types.laptop.id) }

	let(:component) { create_cmdb_component }

	let(:component_type) { Asset::ComponentConstants::COMP_KEY_BY_TYPE.key(:processor) }

	describe "#list_components" do

		it "should list components" do
			component
			get :list_components, params: { :item_id => config_item.display_id, :ref_id => config_item.ci_type.ref_id }
			expect(response).to be_successful
			response.should render_template "cmdb/components/_list_components"
		end

	end

	describe "#new" do

		it "should go to the New Component page " do
			get :new, :format => 'html', params: { :item_id => config_item.display_id, :component_type => component_type }
			expect(response).to be_successful
			response.body.should =~ /"\/cmdb\/items\/#{config_item.display_id}\/components\"/
			response.should render_template "cmdb/components/_new_form"
		end

	end

	describe "#create" do

		it "should create a New Component" do
			post :create, params: { :item_id => config_item.display_id, :cmdb_component => { :component_type => component_type, :data_set_attr => data_set_attr } }, :format => 'js'
			assigns[:component].new_record?.should be_falsey
			expect(response).to be_successful
			response.should render_template "cmdb/components/_update_list"
			response.body.should =~ /Add Component/
		end

		it "should create a New Component with valid account_id, config_item_id when invalid params(account,config_item_id) are sent" do
			post :create, params: { item_id: config_item.display_id, cmdb_component: { component_type: component_type, data_set_attr: data_set_attr, account_id: @account.id + 1, config_item_id: config_item.display_id } }, format: 'js'
			assigns[:component].new_record?.should be_falsey
			expect(assigns[:component].account_id).to be_eql(@account.id)
			expect(assigns[:component].config_item_id).to be_eql(config_item.id)
		end

		it "should create another set for same Component type" do
			post :create, params: { :item_id => Cmdb::ConfigItem.find(component.config_item_id).display_id, :cmdb_component => { :component_type => component_type, :data_set_attr => data_set_attr } }, :format => 'js'
			assigns[:component].new_record?.should be_falsey
			expect(response).to be_successful
			response.should render_template "cmdb/components/_update_list"
			response.body.should =~ /Add Component/
		end

  it 'should not call search when updated is false' do
    allow_any_instance_of(Cmdb::Component).to receive(:config_key).and_return(:dummy)
    create_cmdb_component
    expect(Search::V2::Utils).not_to receive(:enqueue_v2_worker)
  end

	end

	describe "#edit" do

		it "should go the Edit page" do
			get :edit, :format => 'html', params: { :item_id => config_item.display_id, :component_type => component_type, :key => component.data_set.keys[0], :id => component.id }
			expect(response).to be_successful
			response.body.should =~ /#{Regexp.escape(CGI.escapeHTML(component.data_set.keys[0]))}/
			response.should render_template "cmdb/components/_edit_form"
		end

		it "should throw record not found for invalid id" do
			get :edit, format: 'html', params: { item_id: 100000000, component_type: component_type, key: component.data_set.keys[0], id: component.id }
			response.should be_successful
			response.body.should =~ /The content you are looking for is, not available in this portal/
		end

		it "should throw record not found for invalid workspace" do
			secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
			Workspace.primary_workspace.make_current
			new_config_item = create_config_item(ci_type_id: @account.ci_types.laptop.id, workspace_id: secondary_workspace.display_id)
			new_component = create_cmdb_component
			new_component_type = Asset::ComponentConstants::COMP_KEY_BY_TYPE.key(:processor)
			get :edit, format: 'html', params: { item_id: new_config_item.display_id, component_type: new_component_type, key: new_component.data_set.keys[0], id: new_component.id }
			response.should be_successful
			response.body.should =~ /The content you are looking for is, not available in this portal/
		end

	end

	describe "#update" do 

		it "should Update a Component" do
			edited_content = Faker::Lorem.words(number: 2).join()
			data_set = data_set_attr
			data_set[:manufacturer] = edited_content
			put :update, params: { :item_id => config_item.display_id, :id => component.id, :key => "#{component.data_set.keys[0]}",:cmdb_component => { :component_type => component_type, :data_set_attr => data_set } }, :format => 'js'
			expect(response).to be_successful
			@account.config_items.find(config_item.id).cmdb_components[0].data_set.values[0]["manufacturer"].should == edited_content
			response.should render_template "cmdb/components/_update_list"
		end	

	end

	describe "#delete" do

		it "should Delete a Component" do
			delete :destroy, params: { :key => "#{component.data_set.keys[0]}", :item_id => config_item.display_id, :id => component.id }
			expect(response).to be_successful
			response.body.should =~ /Destroyed/
			config_item.reload.cmdb_components.should be_empty
		end

	end

	describe "#get_component_elements" do

		it "should get Component Elements" do
			get :get_component_elements, params: { :item_id => config_item.display_id, :component_type => component.component_type }
			expect(response).to be_successful
			component.data_set.keys.each do |elem|
				escaped = Regexp.escape(ERB::Util.html_escape(elem))
				response.body.should =~ /#{escaped}/
			end
		end

	end

end
