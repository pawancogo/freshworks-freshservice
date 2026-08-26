require_relative '../../spec_helper'

describe Cmdb::LocationsController do
  include Cmdb::CmdbTestHelper
  include RolesHelper
  include Cmdb::ProductHelper
  include Cmdb::RedisClearHelper
  include ControllerTestHelper
  include ClientHelper

  setup :activate_authlogic

  let(:location) { create_location }

  before do
    remove_total_asset_key(@account)
    @account.reload
    login_admin
  end

  describe "#new" do

    it "should go to the new location page" do
      get :new, :format => 'html'
      expect(response).to be_successful
      response.should render_template "cmdb/locations/new"
    end

  end

  describe "#create" do

    it "should create a location" do
      name = Faker::Lorem.characters(number: 30)
      post :create, params: { cmdb_location: { name: name, parent_id: location.id.to_s,
                                        email: @agent.email, contact_name: @agent.name, phone: '',
                                        address_attributes: { first_name: '', last_name: '', address1: '',
                                                address2: '', city: '', state: '', country: '', zip: ''}
                                       } }
      response.should redirect_to cmdb_locations_path
      @account.cmdb_locations.find_by(name: name).should be_an_instance_of Cmdb::Location
      msg = "#{assigns[:item].name}" + " was successfully created."
      flash[:notice].should == msg
    end

    it 'should create a location with values nullified for empty fields' do
      name = Faker::Lorem.characters(number: 30)
      post :create, params: { cmdb_location: { name: name, parent_id: location.id.to_s,
              email: '', contact_name: '', address_attributes: { first_name: '', last_name: '', address1: '', address2: '', city: '', state: '', country: '', zip: ''} } }
      response.should redirect_to cmdb_locations_path
      created_location = @account.cmdb_locations.find_by(name: name)
      expect(created_location.phone).to be_nil
      expect(created_location.contact_name).to be_nil
      expect(created_location.email).to be_nil
      created_location.destroy
    end

    it "should not create a location with existing name" do
      post :create, params: { cmdb_location: { name: location.name, parent_id: location.id.to_s,
                                        email: @agent.email, contact_name: @agent.name, phone: '',
                                        address_attributes: { first_name: '', last_name: '', address1: '',
                                                address2: '', city: '', state: '', country: '', zip: ''}
                                       } }
      @account.cmdb_locations.where(name: location.name).count.should == 1
      msg = assigns[:item].errors.messages.values.join(" ")
      flash[:error].should == msg
    end

    it "should deny access" do
      name = Faker::Lorem.characters(number: 30)
      user = add_new_user(@account)
      log_in(user)
      post :create, params: { cmdb_location: { name: name, parent_id: location.id.to_s,
                                        email: @agent.email, contact_name: @agent.name, phone: '',
                                        address_attributes: { first_name: '', last_name: '', address1: '',
                                                address2: '', city: '', state: '', country: '', zip: ''}
                                       } }
      expect(response.status).to eq 302
      response.body.should =~ /You are being <a href="http:\/\/#{@account.full_domain}\/support\/login\">redirected<\/a>/
    end

    it "should deny access for agent without manage configurations privilege" do
      name = Faker::Lorem.characters(number: 30)
      now = (Time.now.to_f*1000).to_i
      role = create_role( { name: "Sample Admin Role -  #{now}",
                            privilege_list: ["manage_tickets", "0", "manage_agents", "manage_change_templates", '', "0", "0", "0", "view_admin"]} )
      agent = add_test_agent(@account,{role: role.id})
      log_in(agent)
      post :create, params: { cmdb_location: { name: name, parent_id: location.id.to_s,
                                        email: @agent.email, contact_name: @agent.name, phone: '',
                                        address_attributes: { first_name: '', last_name: '', address1: '',
                                                                 address2: '', city: '', state: '', country: '', zip: ''}
                                        } }
      expect(response.status).to eq 302
      response.body.should =~ /You are being <a href="http:\/\/#{@account.full_domain}\/support\/login\">redirected<\/a>/
    end

  end

  describe "#show" do

    it "should show all locations" do
      5.times { create_location }
      get :index, :format => 'html'
      expect(response).to be_successful
      response.should render_template "cmdb/locations/index"
    end

    it "should show all locations hierarchy" do
      locations = []
      locations << level_0_location = create_location
      locations << level_1_location = create_location(parent_id: level_0_location.id.to_s)
      locations << level_2_location = create_location(parent_id: level_1_location.id.to_s)
      locations << level_3_location = create_location(parent_id: level_2_location.id.to_s)
      locations << create_location(parent_id: level_3_location.id.to_s)
      get :hierarchy, :format => 'json'
      expect(response).to be_successful
      result = JSON.parse(response.body)
      location_result = result.select {|x| x["metadata"]["name"].include?(level_0_location.name)}[0]
      locations.each do |location|
        expect(location_result["metadata"]["name"]).to eq(location.name)
        expect(location_result["metadata"]["level"]).to eq(location.ancestry_depth)
        location_result = location_result["children"][0]
      end
    end

    it 'should render 401 access denied for locations hierarchy when current user is not present and anonymous_tickets is not enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:anonymous_tickets).and_return(false)
      UserSession.find.destroy
      get :hierarchy, format: 'json'
      expect(response.status).to eq(401)
    end

    it 'should return locations hierarchy when current user is not present and anonymous_tickets is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:anonymous_tickets).and_return(true)
      UserSession.find.destroy
      get :hierarchy, format: 'json'
      expect(response).to be_successful
    end

    context 'when account mode is msp', account_mode: :msp do
      let(:client1) { create_client(primary: false) }
      let(:client2) { create_client(primary: false) }

      before do
        @location1 = create_location(workspace_id: client1.display_id)
        @location2 = create_location(workspace_id: client2.display_id)
      end

      context 'when client id is not passed in params' do
        it 'shows all locations in the hierarchy' do
          get :hierarchy, format: :json
          expect(response).to have_http_status(:ok)
          location_names = parsed_response.map { |loc| loc['metadata']['name'] }
          expect(location_names).to include(@location1.name, @location2.name)
        end
      end

      context 'when workspace_id is passed in params' do
        it 'shows only locations for the given workspace' do
          get :hierarchy, params: { workspace_id: client1.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          location_names = parsed_response.map { |loc| loc['metadata']['name'] }
          expect(location_names).to include(@location1.name)
          expect(location_names).not_to include(@location2.name)
        end
      end
    end
  end

  describe "#edit" do

    it "should edit a location" do
      get :edit, params: { :id => location.id }
      expect(response).to be_successful
      response.should render_template "cmdb/locations/edit"
      response.body.should =~ /#{location.name}/
    end
  end

  describe "#update" do

    it "should update a location" do
      edited_name = "Edited Name_#{Time.now}"
      put :update, params: { cmdb_location: {  name: edited_name, email: @agent.email, contact_name: @agent.name, phone: '',
                                          address_attributes: { first_name: '', last_name: '', address1: '',
                                          address2: '', city: '', state: '', country: '', zip: ''}
                                        }, :id => location.id }
      location.reload.name.should be_eql(edited_name)
      response.should redirect_to cmdb_locations_path
      msg = "#{assigns[:item].name}" + " was successfully updated."
      flash[:notice].should == msg
    end

    it 'should nullify values updated with empty string' do
      location_to_update = create_location
      put :update, params: { cmdb_location: { email: '', contact_name: ''}, id: location_to_update.id }
      location_to_update.reload
      expect(location_to_update.contact_name).to be_nil
      expect(location_to_update.email).to be_nil
      location_to_update.destroy
    end

    it "should not update a location" do
      existing_location = create_location
      put :update, params: { cmdb_location: { name: existing_location.name, email: @agent.email, contact_name: @agent.name, phone: '',
                                      address_attributes: { first_name: '', last_name: '',
                                      address1: '', address2: '', city: '', state: '', country: '', zip: ''}
                                    },  :id => location.id }
      msg = assigns[:item].errors.messages.values.join(" ")
      flash[:error].should == msg
      @account.cmdb_locations.find(location.id).name.should be_eql(location.name)
    end

    it "should update a parent location" do
      parent_location = create_location
      put :update, params: { cmdb_location: {  parent_id: parent_location.id, email: @agent.email, contact_name: @agent.name, phone: '',
                                          address_attributes: { first_name: '', last_name: '', address1: '',
                                          address2: '', city: '', state: '', country: '', zip: ''}
                                        }, :id => location.id }
      location.reload.parent_id.should be_eql(parent_location.id)
      response.should redirect_to cmdb_locations_path
      msg = "#{assigns[:item].name}" + " was successfully updated."
      flash[:notice].should == msg
    end

    it "should not update parent location of the item which have children" do
      parent = create_location
      put :update, params: { cmdb_location: {  parent_id: parent.id, email: @agent.email, contact_name: @agent.name, phone: '',
                                          address_attributes: { first_name: '', last_name: '', address1: '',
                                          address2: '', city: '', state: '', country: '', zip: ''}
                                        }, :id => location.id }
      grand_parent = create_location
      put :update, params: { cmdb_location: {  parent_id: grand_parent.id, email: @agent.email, contact_name: @agent.name, phone: '',
                                          address_attributes: { first_name: '', last_name: '', address1: '',
                                          address2: '', city: '', state: '', country: '', zip: ''}
                                        }, :id => parent.id }
      msg = assigns[:item].errors.full_messages.join(', ')
      flash[:error].should == msg
    end

    it "should not update a location as parent which is already at depth 4" do
      parent_location = create_location
      4.times do
        child_location = create_location
        put :update, params: { cmdb_location: {  parent_id: parent_location.id, email: @agent.email, contact_name: @agent.name, phone: '',
                                          address_attributes: { first_name: '', last_name: '', address1: '',
                                          address2: '', city: '', state: '', country: '', zip: ''}
                                        }, :id => child_location.id }
        parent_location = child_location
      end
      put :update, params: { cmdb_location: {  parent_id: parent_location.id, email: @agent.email, contact_name: @agent.name, phone: '',
                                          address_attributes: { first_name: '', last_name: '', address1: '',
                                          address2: '', city: '', state: '', country: '', zip: ''}
                                        }, :id => location.id }
      location.reload.parent_id.should_not == parent_location.id
      msg = assigns[:item].errors.messages.values.join(" ")
      flash[:error].should == msg
    end
  end

  describe "#destroy" do

    it "should delete a location" do
      delete :destroy, params: { :id => location.id }
      expect(response).to be_successful
      DestroyLocationWorker.drain
      @account.cmdb_locations.find_by(id: location.id).should be_nil
    end

    it "should not delete location when assets are associated" do
      create_config_item(ci_type_id: @account.ci_types.hardware,location_id: location.id)
      delete :destroy, params: { :id => location.id }
      result = JSON.parse(response.body)["status"]
      expect(result).to eq false
    end

    it "triggers the destroy function and Sidekiq job immediately, and verifies locations are deleted" do
      # Create a parent location with sub-locations
      parent_location = create_location
      sub_locations = Array.new(6) { create_location(parent_id: parent_location.id) }

      # Trigger the destroy action
      delete :destroy, params: { id: parent_location.id }

      # Perform the Sidekiq job immediately
      DestroyLocationWorker.drain

      # Verify that all sub-locations and the parent location are deleted
      sub_locations.each do |sub_location|
        expect(Cmdb::Location.find_by(id: sub_location.id)).to be_nil
      end
      expect(Cmdb::Location.find_by(id: parent_location.id)).to be_nil
    end

    context 'when ITAM is powered from Device42' do
      before do
        @account.enable_itam_powered_from_device42!
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      it 'should not delete location when buildings exist' do
        allow(Itam::Building).to receive(:locations_present?).and_return(true)

        delete :destroy, params: { id: location.id }

        result = JSON.parse(response.body)
        expect(result["status"]).to eq false
        expect(result["errors"]).to be_present
        expect(result["errors"]).to be_an(Array)
        expect(result["errors"].first).to be_a(String)
      end

      it 'should delete location when buildings do not exist' do
        allow(Itam::Building).to receive(:locations_present?).and_return(false)

        delete :destroy, params: { id: location.id }

        expect(response).to be_successful
        result = JSON.parse(response.body)
        expect(result["status"]).to eq true
      end

      it 'should include subtree_ids when checking for buildings' do
        child_location = create_location(parent_id: location.id)
        location.reload

        allow(Itam::Building).to receive(:locations_present?) do |location_ids|
          expect(location_ids).to be_an(Array)
          expect(location_ids).to include(child_location.id)
          false
        end

        delete :destroy, params: { id: location.id }

        expect(Itam::Building).to have_received(:locations_present?)
        expect(response).to be_successful
      end

      it 'should include all nested child locations in subtree_ids' do
        child_location = create_location(parent_id: location.id)
        grandchild_location = create_location(parent_id: child_location.id)
        location.reload

        allow(Itam::Building).to receive(:locations_present?) do |location_ids|
          expect(location_ids).to be_an(Array)
          expect(location_ids).to include(child_location.id, grandchild_location.id)
          false
        end

        delete :destroy, params: { id: location.id }

        expect(Itam::Building).to have_received(:locations_present?)
        expect(response).to be_successful
      end
    end

    context 'when ITAM is not powered from Device42' do
      before do
        @account.clear_itam_powered_from_device42!
      end

      it 'should skip building check and allow deletion' do
        expect(Itam::Building).not_to receive(:locations_present?)

        delete :destroy, params: { id: location.id }

        expect(response).to be_successful
        result = JSON.parse(response.body)
        expect(result["status"]).to eq true
      end
    end
  end

  context 'when user has sufficient privilege' do
    before(:each) do
      role = create_role({privilege_list: [:view_locations, :manage_locations]})
      ws_info = {
        workspace_info: [
          { workspace_id: Account.current.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id, role_type: Role::ROLE_TYPES[:admin]  }] }
        ]
      }
      agent = add_test_agent(@account, ws_info)
      login_as(agent)
    end

    it 'should show all locations' do
      5.times { create_location }
      get :index, formate: 'html'
      expect(response).to be_successful
      expect(response).to render_template("cmdb/locations/index")
    end

    it 'should create a location' do
      name = Faker::Lorem.characters(number: 30)
      post :create, params: { cmdb_location: { name: name, parent_id: location.id.to_s,
              email: '', contact_name: '', address_attributes: { first_name: '', last_name: '', address1: '', address2: '', city: '', state: '', country: '', zip: ''} } }
      expect(response).to redirect_to(cmdb_locations_path)
      expect(@account.cmdb_locations.find_by(name: name)).to be_an_instance_of(Cmdb::Location)
      expect(flash[:notice]).to eq("#{assigns[:item].name} was successfully created.")
    end

    it 'should edit a location' do
      get :edit, params: { id: location.id }
      expect(response).to be_successful
      expect(response).to render_template("cmdb/locations/edit")
    end

    it 'should update a location' do
      edited_name = "Edited Name_#{Time.zone.now}"
      put :update, params: { cmdb_location: {  name: edited_name, email: @agent.email, contact_name: @agent.name, phone: '',
                                          address_attributes: { first_name: '', last_name: '', address1: '',
                                          address2: '', city: '', state: '', country: '', zip: ''}
                                        }, id: location.id }
      expect(response).to redirect_to(cmdb_locations_path)
      expect(flash[:notice]).to eq("#{assigns[:item].name} was successfully updated.")
    end

    it "should delete a location" do
      delete :destroy, params: { id: location.id }
      expect(response).to be_successful
      DestroyLocationWorker.drain
      expect(@account.cmdb_locations.find_by(id: location.id)).to be_nil
    end
  end

  context 'when user has insufficient privilege' do
    before(:each) do
      role = create_role({privilege_list: [:manage_tickets]})
      agent = add_agent(@account, {role: role.id})
      login_as(agent)
    end

    it 'should deny access to locations index' do
      get :index, format: 'html'
      expect(response).to have_http_status(:found)
      expect(response.body).to match(%r{You are being <a href="http://#{@account.full_domain}/support/login">redirected</a>})
    end

    it 'should deny access to create location' do
      name = Faker::Lorem.characters(number: 30)
      post :create, params: { cmdb_location: { name: name, parent_id: location.id.to_s,
              email: '', contact_name: '', address_attributes: { first_name: '', last_name: '', address1: '', address2: '', city: '', state: '', country: '', zip: '' } } }
      expect(response).to have_http_status(:found)
      expect(response.body).to match(%r{You are being <a href="http://#{@account.full_domain}/support/login">redirected</a>})
    end

    it 'should deny access to edit location' do
      get :edit, params: { id: location.id }
      expect(response).to have_http_status(:found)
      expect(response.body).to match(%r{You are being <a href="http://#{@account.full_domain}/support/login">redirected</a>})
    end

    it 'should deny access to update location' do
      put :update, params: { cmdb_location: { name: "New Name" }, id: location.id }
      expect(response).to have_http_status(:found)
      expect(response.body).to match(%r{You are being <a href="http://#{@account.full_domain}/support/login">redirected</a>})
    end

    it 'should deny access to delete location' do
      delete :destroy, params: { id: location.id }
      expect(response).to have_http_status(:found)
      expect(response.body).to match(%r{You are being <a href="http://#{@account.full_domain}/support/login">redirected</a>})
    end
  end
end
