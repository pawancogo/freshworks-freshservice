require 'spec_helper'

describe Admin::ChangeManagementController do
  include RolesHelper

  setup :activate_authlogic
    
  describe "Feature Enabled Tests" do

    it "With Roles and Feature Enabled - Check index" do
      role = create_change_lifecycle_role
      user = add_test_agent(@account,{role: role.id})
      log_in(user)
    	get :index
    	response.should render_template("admin/change_management/index")
    end

    it "With Roles and Feature Enabled - Check show" do
      role = create_change_lifecycle_role
      user = add_test_agent(@account,{role: role.id})
      log_in(user)
      ActsAsTenant.current_tenant = @account
    	state_flow = @account.stateflows.first
    	get :show, params: { id: state_flow.id }
    	response.should render_template("admin/change_management/show")
    end

    it "With Roles Disabled and Feature Enabled - Check index" do
      role = create_sample_admin_role
      agent = add_test_agent(@account,{role: role.id})
      log_in(agent)
      get :index
      response.body =~ /access_denied/
    end

    it "With Roles Disabled and Feature Enabled - Check show" do
      role = create_sample_admin_role
      agent = add_test_agent(@account,{role: role.id})
      log_in(agent)
      ActsAsTenant.current_tenant = @account
      state_flow = @account.stateflows.first
      get :show, params: { id: state_flow.id }
      response.body =~ /access_denied/
    end
  end


  it "With Feature and Role Disabled - Check index" do
    log_in(@agent)
    get :index
    response.body =~ /access_denied/
  end

  it "With Feature and Role Disabled- Check show" do
    log_in(@agent)
    ActsAsTenant.current_tenant = @account
    state_flow = @account.stateflows.first
    get :show, params: { id: state_flow.id }
    response.body =~ /access_denied/
  end

  private

  def create_change_lifecycle_role
    now = (Time.now.to_f*1000).to_i
    create_role( { :name => "Change LifeCycle Role -  #{now}", 
                  :privilege_list => ["manage_tickets", "0", "manage_change_lifecycle", "", "0", "0", "0", "view_admin"]} )
  end

  def create_sample_admin_role
    now = (Time.now.to_f*1000).to_i
    create_role( { name: "Sample Admin Role -  #{now}",
                   privilege_list: ["manage_tickets", "0", "manage_agents", "manage_change_templates", "", "0", "0", "0", "view_admin"] } )
  end


end
