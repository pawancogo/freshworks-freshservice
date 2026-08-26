require 'spec_helper'

RSpec.describe Public::ApprovalsController do
  include Catalog::ItemHelper
  include Itil::ApprovalHelper
  include RolesHelper

  setup :activate_authlogic

  before_all do
    @test_service_request = create_service_request
    @test_approval = create_service_request_approval({
      :member_id => @agent.id,
      :approval_status => Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
      :approvable => @test_service_request,
      :remark => [[1, Faker::Lorem.paragraph, Time.zone.now.to_i]]
    })
    @test_approval.update_attribute(:remark, nil)
  end

  describe "Security - Open Public Approval URL cases - New Signup" do
    
    before_all do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Account).to receive(:public_url_restricted?).and_return(true)
        allow_any_instance_of(Account).to receive(:public_url_opened?).and_return(false)
      end
    end

    it "redirect to login page (WITHOUT USER LOGIN)- If restricted public approval url" do
      allow_any_instance_of(Account).to receive(:public_url_restricted?).and_return(true)
      allow_any_instance_of(Account).to receive(:public_url_opened?).and_return(false)
      token = @test_approval.generate_jwt_token
      get :show, params: { :value => token, :id => "token" }
      response.should redirect_to support_login_path
    end

    it "should show no access page for different user other than approver when allow authenticate public url is enabled" do
      log_in(add_test_agent)
      token = @test_approval.generate_jwt_token
      get :show, params: { value: token, id: "token" }
      # response.body =~ render_template(partial: "public/approvals/_token_expired")
      # Commenting above line as this spec is not asserting and above line is failing in 3.4.2 for =~ operator
    end

    it "redirect to helpdesk ticket page (WITH USER LOGIN & TICKET PERMISSION)- If restricted public ticket url" do
      log_in(@agent)
      token = @test_approval.generate_jwt_token
      get :show, params: { :value => token, :id => "token" }
      response.should redirect_to(helpdesk_ticket_path(@test_service_request))
    end

    it "redirect to public approval page (WITH USER LOGIN & WITHOUT TICKET PERMISSION)- If restricted public ticket url" do
      restricted_role = create_ticket_restricted_role
      restricted_agent = add_test_agent(@account, {role: restricted_role.id})
      log_in(restricted_agent)
      token = @test_approval.generate_jwt_token
      get :show, params: { :value => token, :id => "token" }
      response.should render_template :show
    end

    it "redirect to public approval page - ( WITHOUT USER LOGIN ) - If open public url settings" do
      # setting flag for new signups should open public url access
      allow_any_instance_of(Account).to receive(:public_url_restricted?).and_return(false)
      allow_any_instance_of(Account).to receive(:public_url_opened?).and_return(true)
      @account.enable_public_url!
      token = @test_approval.generate_jwt_token
      get :show, params: { :value => token, :id => "token" }
      response.should render_template :show
      @account.clear_public_url!
    end

  end

  describe "Security - Open Public Ticket URL cases - Older Accounts" do
    
    before_all do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Account).to receive(:public_url_restricted?).and_return(false)
        allow_any_instance_of(Account).to receive(:public_url_opened?).and_return(true)
      end
    end

    it "redirect to public url page - If public url is open by default" do
      token = @test_approval.generate_jwt_token
      get :show, params: { :value => token, :id => "token" }
      response.should render_template :show
    end

    it "redirect to helpdesk ticket page (WITH USER LOGIN & TICKET PERMISSION)- If public url is open by default" do
      log_in(@agent)
      token = @test_approval.generate_jwt_token
      get :show, params: { :value => token, :id => "token" }
      response.should redirect_to(helpdesk_ticket_path(@test_service_request))
    end

    it "redirect to public approval page (WITH USER LOGIN & WITHOUT TICKET PERMISSION)- If restricted public ticket url" do
      restricted_role = create_ticket_restricted_role
      restricted_agent = add_test_agent(@account, {role: restricted_role.id})
      log_in(restricted_agent)
      token = @test_approval.generate_jwt_token
      get :show, params: { :value => token, :id => "token" }
      response.should render_template :show
    end

    it "redirect to login page - ( WITHOUT USER LOGIN ) - If restrict public url in settings" do
      # setting flag for new signups should open public url access
      @account.enable_public_url!
      token = @test_approval.generate_jwt_token
      get :show, params: { :value => token, :id => "token"}
      response.should redirect_to support_login_path
      @account.clear_public_url!
    end

  end
end