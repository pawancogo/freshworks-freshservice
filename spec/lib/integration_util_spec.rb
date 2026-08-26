require 'spec_helper'

RSpec.describe Integrations::Util do
  include Integrations::Util
  include TicketHelper
  include GroupHelper

 before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @test_ticket = create_ticket({ :status => 2 }, create_group(@account, {:name => "Tickets"}))
    @app_id = Integrations::Application.find_by(name: "pivotal_tracker")
    new_installed_application = FactoryBot.build(
      :installed_application,
      application_id: @app_id.id,
      account_id: @account.id,
      configs: {
        inputs: {
          'api_key' => 'dummytoken',
          'pivotal_update' => '1',
          'webhooks_applicationid' => ['1106038']
        }
      }
    )
    @new_installed = new_installed_application.save(:validate => false)
    integrated_res = FactoryBot.build(:integrated_resource, :installed_application_id => new_installed_application.id,
                    :remote_integratable_id => "1106038/stories/73687832", :local_integratable_id => @test_ticket.display_id,
                    :local_integratable_type => "issue-tracking", :account_id => @account.id)
    resp = integrated_res.save!
    @response = { :pivotal_message => "success"}
  end

  it 'should split resource' do
  	resource = Integrations::IntegratedResource.all
  	app = Integrations::InstalledApplication.find_by(application_id: @app_id)
    pivotal_tracker_split_resource(resource,app)
    resource.should_not be_nil
  end
  it 'should split resource without webhook applicationid' do
    @application = FactoryBot.build(:application, name: "pivotal_tracker",
                                    display_name: "pivotal_tracker",
                                    listing_order: 40,
                                    options: {},
                                    application_type: "pivotal_tracker")
    @application.save(validate: false)
    new_installed_application = FactoryBot.build(:installed_application, application_id: @application.id,
                                              account_id: @account.id,
                                              configs: {inputs: { api_key: "", pivotal_update:"1"}}
                                              )
    new_installed_application.save(validate: false)
    integrated_res = FactoryBot.build(:integrated_resource, installed_application_id: new_installed_application.id,
                    remote_integratable_id: "1106038/stories/73687832", local_integratable_id: @test_ticket.display_id,
                    local_integratable_type: "issue-tracking", account_id: @account.id)
    integrated_res.save!
    resource = Integrations::IntegratedResource.all
    app = Integrations::InstalledApplication.find_by(application_id: @application.id)
    pivotal_tracker_split_resource(resource, app)
    resource.should_not be_nil
  end
end
