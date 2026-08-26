require 'spec_helper'

describe Integrations::IntegratedResourcesController do
  include TicketHelper
  include GroupHelper

  setup :activate_authlogic

  before do
    #@account = create_test_account
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Tickets"}))
    application_id = Integrations::Application.find_by(name: 'pivotal_tracker').id
    @new_application = FactoryBot.build(:application, :name => "pivotal_tracker",
                                    :display_name => "pivotal_tracker",
                                    :listing_order => 23,
                                    :options => {
                                        :keys_order => [:api_key, :pivotal_update],
                                        :api_key => { :type => :text, :required => true, :label => "integrations.pivotal_tracker.api_key", :info => "integrations.pivotal_tracker.api_key_info"},
                                        :pivotal_update => { :type => :checkbox, :label => "integrations.pivotal_tracker.pivotal_updates"}
                                    },
                                    :application_type => "pivotal_tracker")
    @new_application.save(:validate => false)

    @new_installed_application = FactoryBot.build(:installed_application, application_id: application_id,
                                              account_id: @account.id,
                                              configs: { inputs: { 'api_key' => 'dummytoken', "pivotal_update" => "1"} }
                                              )
    @new_installed_application.save(:validate => false)
    @integrated_res = FactoryBot.build(:integrated_resource, :installed_application_id => @new_installed_application.id,
                    :remote_integratable_id => "1106038/stories/73687832", :local_integratable_id => @test_ticket.id,
                    :local_integratable_type => "issue-tracking", :account_id => @account.id)
    @integrated_res.save!
  end

  before(:each) do
    log_in(@agent)
  end

  it "should create a new IntegratedResource" do
    post :create, params: {
      :integrated_resource => {
        :remote_integratable_id => "ROSH-100",
        :account => @account,
        :local_integratable_id => @test_ticket.display_id,
        :local_integratable_type => "issue-tracking"
      },
      application_id: @new_installed_application.application_id
    }
    response.status.should eql 200
  end

  it "should fail create for a new IntegratedResource" do  
    allow_any_instance_of(Integrations::IntegratedResource).to receive(:save!).and_raise(StandardError)
    post :create, params: {
      :integrated_resource => {
        :remote_integratable_id => "ROSH-100",
        :account => @account,
        :local_integratable_id => @test_ticket.display_id,
        :local_integratable_type => "issue-tracking"
      },
      :application_id => "10"
    }
    response.status.should eql 200
  end

  it "should fail to create for a new IntegratedResource" do
    allow(controller).to receive(:add_account_id).and_return({integrated_resource: {error: 'test_error'}})
    post :create, params: {
        :integrated_resource => {
        :error => "test_error"
        }
    }
    response.status.should eql 200
  end

  it "should fetch a new IntegratedResource of type ItTask(harvest/freshbooks)" do
    post :create, params: {
      integrated_resource: {
        remote_integratable_id: "ROSHE-100",
        account: @account,
        local_integratable_id: @test_ticket.display_id,
        local_integratable_type: "harvest"
      },
      application_id: @new_installed_application.application_id
    }
    response.status.should eql 200
    get :fetch_remote_integration_id, params: {
       integrated_resource: {
        local_integratable_id: @test_ticket.display_id,
        local_integratable_type: "harvest",
        account: @account
       },
       application_id: @new_installed_application.application_id
    }
    response.status.should eql 200
    json_body = JSON.parse(response.body)
    json_body["integrated_resource"].should_not be_nil
    json_body["integrated_resource"]["remote_integratable_id"].eql?("ROSHE-100")
    json_body["integrated_resource"]["local_integratable_type"].eql?("Itil::ItTask")
  end

  it "should fail to fetch a new IntegratedResource of type ItTask(harvest/freshbooks)" do
    post :create, params: {
      integrated_resource: {
        remote_integratable_id: "ROSHE-101",
        account: @account,
        local_integratable_id: @test_ticket.display_id,
        local_integratable_type: "harvest"
      },
      application_id: "10"
    }
    response.status.should eql 200
    get :fetch_remote_integration_id, params: {
       integrated_resource: {
        local_integratable_id: @test_ticket.display_id,
        local_integratable_type: "notKnown",
        account: @account
       },
       application_id: "10"
    }
    json_body = JSON.parse(response.body)
    json_body["status"].should_not be_nil
    json_body["status"].eql?("error")
  end

  it "should fail for fetch integrated resource" do
    allow(controller).to receive(:add_account_id).and_return({integrated_resource: {error: 'test_error'}})
    get :fetch_remote_integration_id, params: {
       integrated_resource: {
        error: "test_error"
       }
    }
    response.status.should eql 200
    json_body = JSON.parse(response.body)
    json_body["status"].should_not be_nil
    json_body["status"].eql?("error")
  end

  it "should render error status for fetch integrated resource" do
    allow_any_instance_of(Integrations::IntegratedResource).to receive(:get_resource).and_raise(StandardError)
    get :fetch_remote_integration_id, params: {
       integrated_resource: {
        error: "test_error"
       }
    }
    response.status.should eql 200
    json_body = JSON.parse(response.body)
    json_body["status"].should_not be_nil
    json_body["status"].eql?("error")
  end

  it "should fail for delete integrated resource" do
    allow_any_instance_of(Integrations::IntegratedResource).to receive(:deleteResource).and_return(nil)
    id = Integrations::IntegratedResource.find_by(remote_integratable_id: "1106038/stories/73687832").id
    delete :delete, params: { :integrated_resource => { :id => id, :remote_integratable_id => "1106038/stories/73687832", :account => @account}}
    response.status.should eql 200
  end


  it "should delete integrated resource" do 
    id = Integrations::IntegratedResource.find_by(remote_integratable_id: "1106038/stories/73687832").id
    delete :delete, params: { :integrated_resource => { :id => id, :remote_integratable_id => "1106038/stories/73687832", :account => @account}}
    response.status.should eql 200
  end
  
  it "should fail for delete integrated resource" do 
    allow(controller).to receive(:add_account_id).and_return({integrated_resource: {error: 'test_error'}})
    delete :delete, params: { :integrated_resource => {:integrated_resource => {
        :error => "test_error"
        }}}
    response.status.should eql 200
  end

  it "should fail for delete integrated resource with Exception" do
    id = allow(Integrations::IntegratedResource).to receive(:deleteResource).and_raise(Exception.new('text'))
    delete :delete, params: { :integrated_resource => { :id => id, :remote_integratable_id => "1106038/stories/73687832", :account => @account}}
    response.status.should eql 200
  end

end
