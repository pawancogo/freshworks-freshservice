require 'spec_helper'

RSpec.describe Admin::Integrations::FreshplugsController do
  include MemcacheKeys
  setup :activate_authlogic

  before(:each) do
    login_admin
    Account.current.account_additional_settings.reload
    Account.current.enable_new_freshplug!
  end

  # it "renders the new application template" do
  #   get 'new'
  #   response.should render_template "admin/integrations/freshplugs/new"
  # end

  it "should create a new application" do
    post :create, params: { :application => {
                                   :display_name => "New Test application",
                                   :description => "New Test application subject",
                                   :script => "<div id='sample_highrise_widget' title='Sample CRM FreshPlug'>{{ticket.requester}}</div>",
                                   :view_pages => ["helpdesk_tickets_show_page_side_bar"]
                                  }}
    application =   Integrations::Application.find_by(display_name: "New Test application")
    response.should redirect_to edit_admin_integrations_freshplug_path(application.id)
  end

  it "renders the edit template of the application" do
    post :create, params: { application: { display_name: 'New Test application',
                                 description: 'New Test application subject',
                                 script: "<div id='sample_highrise_widget' title='Sample CRM FreshPlug'>{{ticket.requester}}</div>",
                                 view_pages: ['helpdesk_tickets_show_page_side_bar']
    }}
    application = Integrations::Application.find_by(display_name: "New Test application")
    get 'edit', params: { id: application.id }
    response.should render_template "admin/integrations/freshplugs/edit"
  end

  it "should update an application" do
    post :create, params: { application: { display_name: 'New Test application',
                                 description: 'New Test application subject',
                                 script: "<div id='sample_highrise_widget' title='Sample CRM FreshPlug'>{{ticket.requester}}</div>",
                                 view_pages: ['helpdesk_tickets_show_page_side_bar']
    }}
    application = Integrations::Application.find_by(display_name: "New Test application")
    put :update, params: { :id => application.id,
                    :application => 
                      {
                       :display_name => "New Test application",
                       :description => "New Test application subject",
                       :script => "<div id='sample_highrise_widget' title='Sample CRM FreshPlug'>{{ticket.requester}}</div>",
                       :view_pages => ["helpdesk_tickets_show_page_side_bar", "contacts_show_page_side_bar"]
                      }
                  }
    application.reload
    application.widget.display_in_pages_option.should eql ["helpdesk_tickets_show_page_side_bar", "contacts_show_page_side_bar"]
    response.should redirect_to edit_admin_integrations_freshplug_path(application.id)
  end

  it "should disable an application(deletes from installed application)" do
    post :create, params: { application: { display_name: 'New Test application',
                                 description: 'New Test application subject',
                                 script: "<div id='sample_highrise_widget' title='Sample CRM FreshPlug'>{{ticket.requester}}</div>",
                                 view_pages: ['helpdesk_tickets_show_page_side_bar']
    }}
    application = Integrations::Application.find_by(display_name: "New Test application")
    put :disable, params: { id: application.id }
    application.reload
    application.installed_applications.should be_blank
    response.status.should eql 200
  end

  it "should enable an application" do
    post :create, params: { application: { display_name: 'New Test application',
                                 description: 'New Test application subject',
                                 script: "<div id='sample_highrise_widget' title='Sample CRM FreshPlug'>{{ticket.requester}}</div>",
                                 view_pages: ['helpdesk_tickets_show_page_side_bar']
    }}
    application = Integrations::Application.find_by(display_name: "New Test application")
    put :enable, params: { id: application.id }
    application.reload
    application.installed_applications.should_not be_nil
    response.status.should eql 200
  end

  it 'should not enable an application when new_freshplug is disabled' do
    post :create, params: { application: { display_name: 'New Test application',
                                 description: 'New Test application subject',
                                 script: "<div id='sample_highrise_widget' title='Sample CRM FreshPlug'>{{ticket.requester}}</div>",
                                 view_pages: ['helpdesk_tickets_show_page_side_bar'] }
    }
    application = Integrations::Application.find_by(display_name: 'New Test application')
    Account.current.clear_new_freshplug!
    put :enable, params: { id: application.id }
    response.status.should eql 401
  end

  it "renders custom widget preview partial" do
    post 'custom_widget_preview'
    response.should render_template("integrations/widgets/_custom_widget_preview")
  end

  it "should delete an aplication" do
    post :create, params: { application: { display_name: 'New Test application',
                                 description: 'New Test application subject',
                                 script: "<div id='sample_highrise_widget' title='Sample CRM FreshPlug'>{{ticket.requester}}</div>",
                                 view_pages: ['helpdesk_tickets_show_page_side_bar']
    }}
    application = Integrations::Application.find_by(display_name: "New Test application")
    delete :destroy, params: { id: application.id }
    app = Integrations::Application.find_by(id: application.id)
    app.should be_nil
    app_details = {
                    "name" => application.display_name,
                    "application_id" => application.id,
                    "classic_plug" => true
                  }
    JSON.parse(response.body).should eql app_details
  end

  it "should get an index page if feature not available" do 
    @account.clear_new_freshplug!
    @account.reload
    get 'new'
    response.should redirect_to integrations_applications_path
  end
end
