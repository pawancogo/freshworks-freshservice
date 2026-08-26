require_relative '../../spec_helper'

describe Cmdb::ItemsController do
	include TicketHelper
	include Cmdb::CmdbTestHelper
	include Itil::ItilModuleHelper
	include Cmdb::ProductHelper
	include Itil::ProblemHelper
	include GroupHelper
	include RolesHelper
	include Cmdb::RedisClearHelper
	include WorkspacesHelper

	setup :activate_authlogic

	before do
		remove_total_asset_key(@account)
		@account.reload
		primary_workspace = Workspace.primary_workspace
        test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_ci manage_ci])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
			{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
          ]
        }
        agent = add_test_esm_agent(@account, ws_info)
        log_in(agent)
		allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
	end

	after(:each) do
		expect(response).to be_successful
	end

	let(:hardware_type) { @account.ci_types.hardware }
	let(:config_item) { create_config_item }
	let(:second_config_item) { create_config_item }
	let(:hardware) { create_config_item(:ci_type_id => @account.ci_types.hardware) }
	let(:relationship) { create_cmdb_relationship } 
	let(:department) { create_itil_department }
	let(:user) { add_new_user(@account) }
	let(:agent_user) { add_test_agent }

	it "should load the fullscreen map page" do
		dept = @account.departments.first
		fwd_rel = hardware.ci_relationships.create(:relationship_id => relationship.id, :secondary => dept)
		get :map_view, params: { :id => hardware.display_id }
		assigns[:map_view][:ciTypeCls].should be_eql(hardware_type.label.downcase)
		assigns[:map_view][:forward].should_not be_empty
		assigns[:map_view][:inverse].should be_empty
		assigns[:relationship_types].count.should be_eql(@account.relationship_types.count)
		response.should render_template "cmdb/items/map_view"
		response.body.should =~ /#{dept.name}/
	end

	it "should load the quick associate dialog with all assets" do
		log_in(get_admin.make_current)
		ci = create_config_item
		get :quick_associate_dialog
		assigns[:all_assets].count.should be_eql(@account.config_items.permissible(User.current).active.map(&:name).uniq.count)
		assigns[:relationship_types].count.should be_eql(@account.relationship_types.count)
		response.should render_template "cmdb/items/_add_asset_dialog"
		response.body.should =~ /#{ci.name}/
	end

	context 'access control in rel_map' do

		before_all do
			new_group = create_group(@account)
			# creating a role with edit ci privilege
			@group_asset_role = create_role({name: Faker::Name.name, privilege_list: ["manage_tickets", "0", "view_ci", "manage_ci", "", "edit_note_own", "0", "0", "0"]})
			group_role_arr = [{ role_id: @group_asset_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
			@new_user = add_agent(@account, {user_roles_attributes: group_role_arr, active: true, group_id: new_group.id})
			create_config_item({group_id: new_group.id, :requester_id => @new_user.id, :ci_type_id => @account.ci_types.hardware.id})
			create_config_item({group_id: create_group(@account).id, :requester_id => @new_user.id, :ci_type_id => @account.ci_types.hardware.id})
		end

		it "should restrict the assets loaded in the dialog based on the agent scope" do
			log_in(@new_user)
			get :quick_associate_dialog
			assigns[:all_assets].count.should eql 1
		end

		it "should load the more assets dialog with hw ci type as default within group scope" do
			log_in(@new_user)
			get :more_assets
			assigns[:items].count.should eql 1
		end

		it "should fetch CI items within the user scope for the selected CI Type" do
			log_in(@new_user)
			get :fetch_selected_ci_items, params: { :ci_type => @account.ci_types.hardware.id }
			assigns[:items].count.should eql 1
		end

	end

	describe "#quick_associate" do

		it "should not quick associate self config item" do
			post :quick_associate, :format => 'html', params: { :type =>"item", :type_id=>["#{hardware.id}"], :relationship_type_id=>"#{relationship.id}", :relationship_type=>"forward_relationship", :obj_id=>"#{hardware.display_id}", :item_id=>"#{hardware.id}" }
			hardware.ci_relationships.should be_empty
		end

		it "should quick associate a config item to a config item" do
			item = second_config_item
			post :quick_associate, :format => 'html', params: { :type =>"item", :type_id=>["#{item.id}"], :relationship_type_id=>"#{relationship.id}", :relationship_type=>"forward_relationship", :obj_id=>"#{hardware.display_id}", :item_id=>"#{hardware.id}" }
			hardware.ci_relationships.should_not be_empty
			assigns[:item].should be_an_instance_of Cmdb::ConfigItem
		end

		it "should not quick associate a config item to a config item of different_workspace" do
			secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
			Workspace.primary_workspace.make_current
			new_config_item = create_config_item(workspace_id: secondary_workspace.display_id)
			post :quick_associate, format: 'html', params: { type: 'item', type_id: ["#{new_config_item.id}"], relationship_type_id: "#{relationship.id}", relationship_type: 'forward_relationship', obj_id: "#{hardware.display_id}", item_id: "#{hardware.id}" }
			hardware.ci_relationships.should be_empty
		end

		it "should not quick associate a config item to a config item of different_workspace for type config_items" do
			secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
			Workspace.primary_workspace.make_current
			new_config_item = create_config_item(workspace_id: secondary_workspace.display_id)
			post :quick_associate, format: 'html', params: { type: 'config_items', type_id: ["#{new_config_item.id}"], relationship_type_id: "#{relationship.id}", relationship_type: 'forward_relationship', obj_id: "#{hardware.display_id}", item_id: "#{hardware.id}" }
			hardware.ci_relationships.should be_empty
		end

		it "should quick associate a config item to a department" do
			post :quick_associate, :format => 'html', params: { :type =>"department", :type_id=>["#{hardware.id}"], :relationship_type_id=>"#{relationship.id}", :relationship_type=>"backward_relationship", :obj_id=>"#{department.id}", :item_id=>"#{department.id}" }
			department.reverse_ci_relationships.should_not be_empty
			assigns[:item].should be_an_instance_of Itil::Department
		end

    it "should quick associate a config item to a software asset" do
      application = create_cmdb_application(name: "test-app-#{rand(1..200)}", status: Cmdb::Application::STATUS_CODES.key(:managed))
      post :quick_associate, format: 'html', params: { type: 'application', type_id: ["#{hardware.id}"], relationship_type_id: "#{relationship.id}", relationship_type: 'forward_relationship', obj_id: "#{application.id}", item_id: "#{application.id}" }
      expect(application.ci_relationships).not_to be_empty
      expect(assigns[:item]).to be_an_instance_of Cmdb::Application
      application.destroy
    end

		it "should not associate a config item to a location" do
			loc = create_location
			post :quick_associate, :format => 'html', params: { :type =>"location", :type_id=>["#{hardware.id}"], :relationship_type_id=>"#{relationship.id}", :relationship_type=>"forward_relationship", :obj_id=>"#{loc.id}", :item_id=>"#{loc.id}" }
			status = JSON.parse(response.body)
	    	status["status"].should eql "Error"
		end

	end

	describe "#get_asset_details" do

		it "should not list location details" do
			loc = create_location
			get :get_asset_details,  :format => 'html', params: { :obj_id => loc.id, :obj_type => "location" }
			status = JSON.parse(response.body)
	    	status["status"].should eql "Error"
		end

		it "should list department details" do
			@account.department_users.create(:department_id => department.id, :user_id => user.id)
			get :get_asset_details,  :format => 'html', params: { :obj_id => department.id, :obj_type => "department" }
			assigns[:item].should be_an_instance_of Itil::Department
			response.should render_template "cmdb/items/_asset_map_department_side_tab"
			response.body.should include(ERB::Util.html_escape(user.name))
		end

		it "should list requester details" do
			ticket = create_ticket({:requester_id => user.id})
			get :get_asset_details,  :format => 'html', params: { :obj_id => user.id, :obj_type => "requester" }
			assigns[:item].should be_an_instance_of User
			response.should render_template "cmdb/items/_asset_map_requester_side_tab"
			response.body.should =~ /#{ticket.subject}/
		end

		it "should list agent details" do
			ticket = create_ticket({:responder_id => agent_user.id})
			get :get_asset_details,  :format => 'html', params: { :obj_id => agent_user.agent.id, :obj_type => "agent" }
			assigns[:item].should be_an_instance_of Agent
			response.should render_template "cmdb/items/_asset_map_requester_side_tab"
			response.body.should =~ /#{ticket.subject}/
		end		

	end

	describe "#bulk_associate_error" do

		it "should not bulk associate if self is added" do
			post :bulk_associate,  :format => 'html', params: { :association_type => "item", :obj_type => "item", :obj_id => config_item.display_id, :rel_data => ["#{relationship.id}"], :assoc_data=>[[true, ["#{config_item.id}"]]] }
			config_item.ci_relationships.should be_empty
		end

		context "valid cases" do

			it "should bulk associate if source is item and association is item" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "item", :obj_type => "item", :obj_id => config_item.display_id, :rel_data => ["#{relationship.id}"], :assoc_data=>[[true, ["#{hardware.id}"]]] }
				assigns[:item].should be_an_instance_of Cmdb::ConfigItem
				config_item.ci_relationships.should_not be_empty
			end

			it "should bulk associate if source is department and association is item" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "item", :obj_type => "department", :obj_id => department.id, :rel_data => ["#{relationship.id}"], :assoc_data=>[[true, ["#{hardware.id}"]]] }
				assigns[:item].should be_an_instance_of Itil::Department
				department.ci_relationships.should_not be_empty
			end

			it "should bulk associate if source is item and association is department" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "department", :obj_type => "item", :obj_id => config_item.display_id, :rel_data => ["#{relationship.id}"], :assoc_data=>[[true, ["#{department.id}"]]] }
				assigns[:item].should be_an_instance_of Cmdb::ConfigItem
				config_item.ci_relationships.should_not be_empty
			end

      it "should bulk associate if source is item and association is software" do
        application = create_cmdb_application(name: "test-app-#{rand(1..200)}", status: Cmdb::Application::STATUS_CODES.key(:discovered))
        post :bulk_associate,  format: 'html', params: { association_type: 'application', obj_type: 'item', obj_id: config_item.display_id, rel_data: ["#{relationship.id}"], assoc_data: [[true, ["#{application.id}"]]] }
        expect(assigns[:item]).to be_an_instance_of Cmdb::ConfigItem
        expect(config_item.ci_relationships).to_not be_empty
        application.destroy
      end

      it "should bulk associate if source is application and association is item" do
        application = create_cmdb_application(name: "test-app-#{rand(1..200)}", status: Cmdb::Application::STATUS_CODES.key(:discovered))
        post :bulk_associate,  format: 'html', params: { association_type: 'item', obj_type: 'application', obj_id: application.id, rel_data: ["#{relationship.id}"], assoc_data: [[true, ["#{hardware.id}"]]] }
        expect(assigns[:item]).to be_an_instance_of Cmdb::Application
        expect(application.ci_relationships).to_not be_empty
        application.destroy
      end

		end

		context "invalid cases" do

			after(:each) do
				status = JSON.parse(response.body)
		    	status["status"].should eql "Error"
			end

			it "should not bulk associate if type is wrong" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "location", :obj_type => "item", :obj_id => config_item.display_id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{hardware.id}\"]]]" }
			end

			it "should not bulk associate if source is department and association is department" do
				dept = create_itil_department
				post :bulk_associate,  :format => 'html', params: { :association_type => "department", :obj_type => "department", :obj_id => dept.id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{department.id}\"]]]" }
				dept.ci_relationships.should be_empty
			end

			it "should not bulk associate if source is user and association is department" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "department", :obj_type => "requester", :obj_id => user.id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{department.id}\"]]]" }
				user.ci_relationships.should be_empty
			end

			it "should not bulk associate if source is agent and association is department" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "department", :obj_type => "agent", :obj_id => agent_user.agent.id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{department.id}\"]]]" }
				agent_user.agent.ci_relationships.should be_empty
			end

			it "should not bulk associate if source is department and association is user" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "requester", :obj_type => "department", :obj_id => department.id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{user.id}\"]]]" }
				department.ci_relationships.should be_empty
			end

			it "should not bulk associate if source is user and association is user" do
				user1 = add_new_user(@account)
				post :bulk_associate,  :format => 'html', params: { :association_type => "requester", :obj_type => "requester", :obj_id => user.id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{user1.id}\"]]]" }
				user.ci_relationships.should be_empty
			end

			it "should not bulk associate if source is agent and association is user" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "requester", :obj_type => "agent", :obj_id => agent_user.agent.id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{user.id}\"]]]" }
				agent_user.agent.ci_relationships.should be_empty
			end

			it "should not bulk associate if source is department and association is agent" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "agent", :obj_type => "department", :obj_id => department.id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{agent_user.agent.id}\"]]]" }
				department.ci_relationships.should be_empty
			end

			it "should not bulk associate if source is user and association is agent" do
				post :bulk_associate,  :format => 'html', params: { :association_type => "agent", :obj_type => "requester", :obj_id => user.id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{agent_user.agent.id}\"]]]" }
				user.ci_relationships.should be_empty
			end

			it "should not bulk associate if source is agent and association is agent" do
				agent_user1 = add_test_agent
				post :bulk_associate,  :format => 'html', params: { :association_type => "agent", :obj_type => "agent", :obj_id => agent_user.agent.id, :rel_data => "[\"#{relationship.id}\"]", :assoc_data=>"[[true, [\"#{agent_user1.agent.id}\"]]]" }
				agent_user.agent.ci_relationships.should be_empty
			end

		end

	end

	describe "#get_child_relationship" do

		it "should not get relationship for location" do
			location = create_location
			get :get_child_relationship,  :format => 'html', params: { :obj_id => location.id, :obj_type => "location" }
			status = JSON.parse(response.body)
		    status["status"].should eql "Error"
		end

		it "should get child relationship for item" do
			hardware.ci_relationships.create(:relationship_id => relationship.id, :secondary => config_item)
			get :get_child_relationship,  :format => 'html', params: { :obj_id => hardware.display_id, :obj_type => "item" }
			assigns[:item].should be_an_instance_of Cmdb::ConfigItem
			assigns[:map_view][:forward].should_not be_empty
			assigns[:map_view][:inverse].should be_empty
		end	

		it "should get child relationship for department" do
			get :get_child_relationship,  :format => 'html', params: { :obj_id => department.id, :obj_type => "department" }
			assigns[:item].should be_an_instance_of Itil::Department
			assigns[:map_view][:forward].should be_empty
			assigns[:map_view][:inverse].should be_empty
		end	

    it "should get child relationship for application" do
      application = create_cmdb_application(name: "test-app-#{rand(1..200)}", status: Cmdb::Application::STATUS_CODES.key(:managed))
      application.ci_relationships.create(relationship_id: relationship.id, secondary: config_item)
      get :get_child_relationship,  format: 'html', params: { obj_id: application.id, obj_type: 'application' }
      expect(assigns[:item]).to be_an_instance_of Cmdb::Application
      expect(assigns[:map_view][:forward]).not_to be_empty
      expect(assigns[:map_view][:inverse]).to be_empty
    end

	end

	it "should get objects which are having children" do
		hardware.ci_relationships.create(:relationship_id => relationship.id, :secondary => department)
		hardware.ci_relationships.create(:relationship_id => relationship.id, :secondary => user)
		hardware.ci_relationships.create(:relationship_id => relationship.id, :secondary => agent_user.agent)
		hardware.ci_relationships.create(:relationship_id => relationship.id, :secondary => config_item)
		config_item.ci_relationships.create(:relationship_id => relationship.id, :secondary => create_itil_department)
		post :have_children,  :format => 'html', params: { :plotted_items => {"Cmdb::ConfigItem" => [config_item.id], "Itil::Department" => [department.id], "User" => [user.id], "Agent" => [agent_user.agent.id]}, :obj_type => "item", :obj_id => hardware.display_id }
		assigns[:item].should be_an_instance_of Cmdb::ConfigItem
		assigns[:next_level].size.should be_eql(1)
		assigns[:next_level]["Cmdb::ConfigItem"].size.should be_eql(1)
		assigns[:next_level]["Cmdb::ConfigItem"][0].should be_eql(config_item.id)
	end

end
