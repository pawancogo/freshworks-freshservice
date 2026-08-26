require 'spec_helper'

RSpec.describe Helpdesk::CustomDashboardsController do
  include Itil::OthersRedis

  setup :activate_authlogic

  before do
    allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
  	@current_user = add_test_agent(@account)
     @agent.make_current
    @account.features.custom_dashboard.create
  end

  before(:each) do
    #log_in(@current_user)
    login_admin
    @agent.make_current
  end

  # moving these cases from dashboard controller spec as dahboard index route has been routed to custom dashboard show endpoint
  # For covering check_account_state method in application controller
  it "should redirect to subscriptions page when the account is not active" do
    @account.subscription.update_column(:state, "suspended")
    get :show, format: "html"
    response.should be_redirect
    response.body =~ %r{#{@account.full_domain}\/subscription}
    @account.subscription.update_column(:state, "trial")
  end

  # For covering check_account_state method in application controller
  it "should access denied page when the account is inactive and non-admin agents" do
    @account.subscription.update_column(:state, "suspended")
    allow_any_instance_of(controller.class).to receive(:privilege?).and_return(false)
    get :show, format: "html"
    response.should be_redirect
    response.body =~ %r{#{@account.full_domain}\/support\/login}
    @account.subscription.update_column(:state, "trial")
  end

  describe 'Ember Dashboard Enabled' do
    describe '#show' do
      it 'should redirect to ember dashboard' do
        get :show
        expect(response).to redirect_to Ember::PathConstants::DASHBOARD_PATH
      end
    end

    describe '#announcement' do
      it 'should redirect to ember dashboard announcement' do
        id = 1
        get :announcement, params: { id: id }
        expect(response).to redirect_to "#{Ember::PathConstants::ANNOUNCEMENT_PATH}/#{id}"
      end
    end
  end
end
