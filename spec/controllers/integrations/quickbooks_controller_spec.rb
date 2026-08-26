require 'spec_helper'

RSpec.describe Integrations::QuickbooksController do
	setup :activate_authlogic

	before_all do
		RSpec::Mocks.with_temporary_scope do
			allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
      @user = add_test_agent(@account)
    end
	  @application = Integrations::Application.find_by(name: "quickbooks")
	  configs_hash = {
	  	inputs: {
	  		'oauth_token' => "qyprdLn4glDy5PYHBvIxdK63v8ELUqGrJFFIWkvam6R9Z9J2",
	  		'oauth_token_secret' => "apKsfmq2WMVUsMy5vVvp5Vkr9KjOQjw5X9SjkOxi",
        'company_id' => "123145721128452",
        'token_renewal_date' => "2019-02-12T12:09:07+05:30",
        'quickbooks_note' => "{{service_desk_name}} {{ticket.subject}}"
	  	}
	  }

	  Integrations::InstalledApplication.upsert_all([{ application_id: @application.id, account_id: @account.id, configs: configs_hash, created_at: Time.current, updated_at: Time.current }])
	  @quickbooks_installed_app = Integrations::InstalledApplication.find_by(application_id: @application.id, account_id: @account.id)
    end

    before(:each) do
	  log_in(@user)
	end

    it "should load success page" do
    	get :render_success, params: { controller: "integrations/quickbooks", action: "render_success" }
    	response.should render_template("integrations/applications/quickbooks_install_success", layout: :remote_configurations)
    end
end
