# frozen_string_literal: true
require 'spec_helper'

describe Fdadmin::AccountsController do
  include RolesHelper
  include WorkspacesHelper
  include UsersHelper
  Fdadmin::AccountsController.skip_before_action :check_freshops_subdomain, :verify_signature
  before(:each) do
    @request.env["HTTP_ACCEPT"] = "application/json"
    allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_return({total_itim_consumed: 100, itim_packs_required: 3})
    @account.make_current
  end
  describe "show action for accounts controller " do
    before :each do
      @account = Account.first
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
    end

    it "must have account id existing in the databsae" do
      @account.should_not be_nil
    end

    it "must response success" do
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
      expect(response).to be_successful
    end
    it "must have plan name and correct product name" do
      cloud_type = "esm"
      ::Subscription::CloudTypes.set_current_as(cloud_type.to_sym)
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
      expect(response).to be_successful
      response_data = JSON.parse(response.body)
      expect(response_data['subscription']['cloud_type']).to eq(cloud_type)
    end
  end

  it 'should get the account url' do
    get :show_domain, params: { account_id: @account.id, subdomain: AppConfig[:freshops_subdomain][PodConfig['CURRENT_POD']], name_prefix: "fdadmin_", path_prefix: nil, account: {} }
    result_hash = JSON.parse(response.body).symbolize_keys
    expect(result_hash[:domain]).to eq(@account.full_domain)
  end

  describe "add feature action for accounts controller" do

    it "must throw exception if feature name is not proper" do
      begin
        expect(@account.features?("MULTIPRODUCT")).to raise_error
      rescue
        # handling rubocop: SuppressedException
      end
    end

    it "must add a feature if does not exist before" do
      @account.features.send("multi_account_msp").save.should be true unless @account.features?("multi_account_msp")
    end

    it "must add multiple feature" do
      put :add_feature, params: { account_id: 1, feature_name: ['sandbox'], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "success")

      put :add_feature, params: { account_id: 1, feature_name: %w[instance_management_enable test], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "notice")
      result_hash.should include(flags: ["test"])

      put :add_feature, params: { account_id: 'a', feature_name: ['sandbox'], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash).to eq({ errors: {"error" => "Record Not Found"}})

    end

    it "must remove multiple feature" do
      put :remove_feature, params: { account_id: 1, feature_name: ['sandbox'], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      puts "Response Body: #{response.body}"
      result_hash.should include(status: "success")

      put :remove_feature, params: { account_id: 1, feature_name: %w[instance_management_enable test], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      puts "Response Body: #{response.body}"
      result_hash.should include(status: "notice")
      result_hash.should include(flags: ["test"])
    end

    it "must show notice if the feature is already present" do
      allow_any_instance_of(Account).to receive(:features?).and_return(true)
      @account.features.safe_send("multi_account_msp").save
      put :add_feature, params: { account_id: 1, feature_name: "multi_account_msp", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "notice")
    end

    it "must add feature when it is not enabled" do
      put :remove_feature, params: { account_id: 1, feature_name: "sandbox", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      put :add_feature, params: { account_id: 1, feature_name: "sandbox", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "success")

      put :add_feature, params: { account_id: 1, feature_name: "sandbox1", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "error")

      put :add_feature, params: { account_id: 'a', feature_name: "multi_account_msp", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash).to eq({ errors: {"error" => "Record Not Found"}})
    end

    # added this case for coverage
    it "must show error if the feature is not destroyed" do
      allow_any_instance_of(Account).to receive(:features?).and_return(true)
      allow_any_instance_of(SandboxFeature).to receive(:destroy).and_return(false)
      put :remove_feature, params: { account_id: 1, feature_name: "sandbox", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
    end

    it "must remove feature when it is not enabled" do
      put :add_feature, params: { account_id: 1, feature_name: "sandbox", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      put :remove_feature, params: { account_id: 1, feature_name: "sandbox", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "success")

      put :remove_feature, params: { account_id: 1, feature_name: "sandbox1", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(error: "error")

      put :remove_feature, params: { account_id: 'a', feature_name: "multi_account_msp", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash).to eq({ errors: {"error" => "Record Not Found"}})
    end

    it "must add flag if the flag is not enabled" do
      post :add_flag, params: { account_id: 1, flag_name: ['public_url'], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      puts "Response Body: #{response.body}"
      result_hash.should include(status: "success")

      post :add_flag, params: { account_id: 1, flag_name: %w[public_url invalid], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "notice")
      result_hash.should include(flags: ["invalid"])

      post :add_flag, params: { account_id: 1, flag_name: 'esm_sandbox', subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "success")

      post :add_flag, params: { account_id: 1, flag_name: 'esm_sandbox', subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(notice: "notice")
    end

    it "must throw error if the flag name is invalid" do
      post :add_flag, params: { account_id: 1, flag_name: ['public_url1'], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      puts "Response Body: #{response.body}"
      result_hash.should include(status: "error")
      result_hash.should include(flags: ['public_url1'])
    end

    it "must remove flag if the flag is enabled" do
      post :remove_flag, params: { account_id: 1, flag_name: ['public_url'], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      puts "Response Body: #{response.body}"
      result_hash.should include(status: "success")

      post :remove_flag, params: { account_id: 1, flag_name: %w[public_url invalid], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "notice")
      result_hash.should include(flags: ["invalid"])

      post :remove_flag, params: { account_id: 1, flag_name: 'esm_sandbox', subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(notice: "notice")

      Account.current.enable_esm_sandbox!
      post :remove_flag, params: { account_id: 1, flag_name: 'esm_sandbox', subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: "success")
    end

    it "must throw error if the flag name is invalid" do
      post :remove_flag, params: { account_id: 1, flag_name: ['public_url1'], subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
      result_hash = JSON.parse(response.body).symbolize_keys
      puts "Response Body: #{response.body}"
      result_hash.should include(status: "error")
      result_hash.should include(flags: ['public_url1'])
    end
  end

  describe "add day pass action for accounts controller" do

    it 'must add passes that are only numeric values' do
      allow(@controller).to receive(:current_user).and_return(Account.current.users.first)
      put :add_day_passes, params: { account_id: 1, passes_count: 'a', subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff' }
      result_hash = JSON.parse(response.body).symbolize_keys
      last_day_pass_purchase = Account.current.day_pass_purchases.last
      expect(last_day_pass_purchase.status).to be_eql(DayPassPurchase::STATUS[:failure])
      expect(last_day_pass_purchase.status_message).to be_eql('At least 1 day pass should be added')
      result_hash.should include(status: 'error')
    end

    it 'must update day passes maximum of 500' do
      allow(@controller).to receive(:current_user).and_return(Account.current.users.first)
      put :add_day_passes, params: { account_id: 1, passes_count: 2, subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff' }
      result_hash = JSON.parse(response.body).symbolize_keys
      last_day_pass_purchase = Account.current.day_pass_purchases.last
      expect(last_day_pass_purchase.status).to be_eql(DayPassPurchase::STATUS[:success])
      result_hash.should include(status: 'success')
    end

    it 'must update day passes maximum of 500, current user is nil' do
      allow(@controller).to receive(:current_user).and_return(nil)
      put :add_day_passes, params: { account_id: 1, passes_count: 2, subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff' }
      result_hash = JSON.parse(response.body).symbolize_keys
      last_day_pass_purchase = Account.current.day_pass_purchases.last
      expect(last_day_pass_purchase.status).to be_eql(DayPassPurchase::STATUS[:success])
      expect(last_day_pass_purchase.performed_by).to be_eql(Account.current.system_user_from_cache.id)
      result_hash.should include(status: 'success')
    end

    it 'must not update day passes greater than 500' do
      allow(@controller).to receive(:current_user).and_return(nil)
      put :add_day_passes, params: { account_id: 1, passes_count: 600, subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff' }
      result_hash = JSON.parse(response.body).symbolize_keys
      last_day_pass_purchase = Account.current.day_pass_purchases.last
      expect(last_day_pass_purchase.status).to be_eql(DayPassPurchase::STATUS[:failure])
      expect(last_day_pass_purchase.status_message).to be_eql("More than #{Fdadmin::AccountsControllerMethods::MAX_DAY_PASSES} day passes cannot be added at a time")
      result_hash.should include(status: 'notice')
    end

    it 'must not update day passes but the request method is wrong' do
      allow(@controller).to receive(:current_user).and_return(nil)
      allow_any_instance_of(ActionController::TestRequest).to(receive(:put?).and_return(false))
      put :add_day_passes, params: { account_id: 1, passes_count: 600, subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff' }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(status: 'success')
    end
  end

  # This route is no longer present, hence commenting this.
  # describe "change accounts url action for accounts controller" do
  #   before :each do
  #     @account = Account.first
  #   end
  #   it "must be routable to change_account_url action" do
  #     {:put=>"fdadmin/accounts/change_url"}.should be_routable
  #   end
  #
  #   it "must check if the new domain is reserved domain" do
  #     put :change_url, :domain_name => @account.full_domain , :new_url => "blog.#{AppConfig[:app_name].downcase}.com" ,:digest => "d80ede8d270d30e3f05702dd4a43b5811420ce8aaa3d917d63093c79591d6f41"
  #     result_hash = JSON.parse(response.body).symbolize_keys
  #     result_hash.should include(:status => "error")
  #   end
  #
  #   it "must check if the current domain and new domain" do
  #     put :change_url, :domain_name => @account.full_domain , :new_url => @account.full_domain,:digest => "d80ede8d270d30e3f05702dd4a43b5811420ce8aaa3d917d63093c79591d6f41"
  #     result_hash = JSON.parse(response.body).symbolize_keys
  #     puts "Change url(current url is same as new) result: #{result_hash}"
  #     result_hash.should include(:status => "notice")
  #   end
  #
  #   it "must succeed if the domain is available" do
  #     put :change_url, :domain_name => @account.full_domain , :new_url => "#{Faker::Lorem.characters(number: 30)}.#{AppConfig[:app_name].downcase}.com" ,:digest => "d80ede8d270d30e3f05702dd4a43b5811420ce8aaa3d917d63093c79591d6f41"
  #     result_hash = JSON.parse(response.body).symbolize_keys
  #     puts "Change url result(new url ): #{result_hash}"
  #     @account.reload
  #     @account.update_attribute(:full_domain, domain)
  #     result_hash.should include(:status => "success")
  #   end
  #
  # end

  describe 'account controller actions for market place' do
    before :each do
      @account = Account.first
      payload = 'sourcemarketplace'.chars.sort.join
      @digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['mkp_secret_key'], payload)
    end

    it 'send account info when source is market place and account id is valid' do
      get :account_info, params: { source: 'marketplace', account_id: @account.id, digest: @digest }
      expect(response.status).to be_eql(200)
      expected_hash = {name: @account.name, full_domain: @account.full_domain, support_email: @account.admin_email, state: @account.subscription&.state, reply_emails: @account.all_email_configs.pluck(:reply_email)}
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash).to match(expected_hash)
    end
  end

  describe 'account controller actions for market place 2.0' do
    before :each do
      @account = Account.first
      @account.freshid_account_id = 10021345
      @account.save(validate: false)
      payload = 'sourcemarketplace_v2'.chars.sort.join
      @digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['mkp_secret_key'], payload)
    end

    it 'send user info when source is market place and user id is valid' do
      get :user_info, params: { source: 'marketplace_v2', user_id: @account.users.first.id, account_id: @account.id, digest: @digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(user_id: @account.users.first.id)
    end

    it 'should send user info with Admin role when user has admin tasks privileges and source is marketplace' do
      allow_any_instance_of(User).to receive_message_chain(:roles, :map).and_return(['IT Agent', 'IT Supervisor', 'Admin'])
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(true)
      get :user_info, params: { source: 'marketplace_v2', user_id: @account.users.first.id, account_id: @account.id, digest: @digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash[:roles]).to include('Admin')
    end

    it 'should send user info without Admin role and other mkp admin identification roles when user does not have admin_tasks privileges and source is marketplace' do
      allow_any_instance_of(User).to receive_message_chain(:roles, :map).and_return(['IT Agent', 'IT Supervisor', 'Account Admin', 'Admin'])
      allow_any_instance_of(User).to receive(:privilege?).with(:admin_tasks).and_return(false)
      get :user_info, params: { source: 'marketplace_v2', user_id: @account.users.first.id, account_id: @account.id, digest: @digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash[:roles]).to_not include('Admin', 'Account Admin')
    end

    it 'should send user info with all accessible workspace ids and names' do
      workspace1 = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
      workspace2 = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
      allow_any_instance_of(User).to receive_message_chain(:allowed_workspaces).and_return([workspace1, workspace2])
      get :user_info, params: { source: 'marketplace_v2', user_id: @account.users.first.id, account_id: @account.id, digest: @digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash[:workspaces]).to eq([{"id" => workspace1.display_id, "name" => workspace1.name}, {"id" => workspace2.display_id, "name" => workspace2.name}])
    end

    it 'should throw 404 when the user_id is not a valid user id' do
      get :user_info, params: { source: 'marketplace_v2', user_id: rand(1000...2000), account_id: @account.id, digest: @digest }
      expect(response).to have_http_status(:not_found)
    end

    it 'should throw 404 when the account_id and user_id are not valid' do
      get :user_info, params: { source: 'marketplace_v2', user_id: rand(1000...2000), account_id: rand(1000...2000), digest: @digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(errors: { 'error' => 'Record Not Found' })
      expect(response).to have_http_status(:not_found)
    end

    it 'send user info when source is market place and email id is valid' do
      get :check_user, params: { source: 'marketplace_v2', email: @account.users.first.email, account_id: @account.id, digest: @digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(user_id: @account.users.first.id)
    end

    it 'send account info when source is market place and account id is valid' do
      get :account_info, params: { source: 'marketplace_v2', account_id: @account.id, digest: @digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(account_id: @account.id)
    end

    it 'should throw 404 when the account_id is not a valid account id ' do
      get :account_info, params: { source: 'marketplace_v2', account_id: rand(1000...2000), digest: @digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(errors: { 'error' => 'Record Not Found' })
      expect(response).to have_http_status(:not_found)
    end

    it 'returns full account_info blueprint for check_domain when source is marketplace_v2' do
      get :check_domain, params: { source: 'marketplace_v2', domain: @account.full_domain, digest: @digest }
      expect(response).to have_http_status(:ok)

      account_for_blueprint = Account.fetch_by_id(DomainMapping.find_by!(domain: @account.full_domain).account_id).make_current
      expected_from_blueprint = Fdadmin::AccountBlueprint.render_as_hash(account_for_blueprint, view: :account_info)
      expected = JSON.parse(
        ActiveSupport::HashWithIndifferentAccess.new(expected_from_blueprint).merge(domain_exist: true).to_json
      ).deep_symbolize_keys

      result_hash = JSON.parse(response.body).deep_symbolize_keys
      expect(result_hash).to eq(expected)
    end

    it 'returns only domain_exist and account_id for check_domain when source is omitted' do
      payload = "domain#{@account.full_domain}".chars.sort.join
      digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['mkp_secret_key'], payload)
      get :check_domain, params: { domain: @account.full_domain, digest: digest }
      expect(response).to have_http_status(:ok)
      result_hash = JSON.parse(response.body).deep_symbolize_keys
      expect(result_hash.keys).to contain_exactly(:domain_exist, :account_id)
      expect(result_hash[:domain_exist]).to be(true)
      expect(result_hash[:account_id]).to eq(@account.id)
    end

    it 'send account info when source is default and domain is valid' do
      payload = "domain#{@account.full_domain}sourcedefault".chars.sort.join
      digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['mkp_secret_key'], payload)
      get :check_domain, params: { source: 'default', domain: @account.full_domain, digest: digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(account_id: @account.id)
    end

    it 'send 404 for account info when source is market place and domain is invalid' do
      get :check_domain, params: { source: 'marketplace_v2', domain: 'something.freshservice.com', digest: @digest }
      expect(response).to have_http_status(:not_found)
    end

    it 'render domain missing response when the domain param is not present' do
      payload = 'sourcedefault'.chars.sort.join
      digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['mkp_secret_key'], payload)
      get :check_domain, params: { source: 'default', digest: digest }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash[:error]).to eq('Domain parameter missing')
    end

    it 'send 404 for account info when source is default and domain is invalid' do
      payload = 'domainsomething.freshservice.comsourcedefault'.chars.sort.join
      digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['mkp_secret_key'], payload)
      get :check_domain, params: { domain: 'something.freshservice.com', digest: digest, source: 'default' }
      expect(response).to have_http_status(:not_found)
    end

    describe 'check_domain with Freshdesk digest' do
      def freshdesk_check_domain_payload(domain)
        ("sourcefreshdesk" + "domain#{domain}").chars.sort.join
      end

      it 'returns 200, account_id, and sets fdadmin source when Freshdesk digest is valid' do
        payload = freshdesk_check_domain_payload(@account.full_domain)
        digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['freshdesk_secret_key'], payload)
        get :check_domain, params: { source: 'freshdesk', domain: @account.full_domain, digest: digest }
        expect(response).to have_http_status(:ok)
        expect(request.env['fdadmin.source']).to eq('freshdesk')
        expect(controller.instance_variable_get(:@request_source)).to eq(:freshdesk)
        result_hash = JSON.parse(response.body).symbolize_keys
        expect(result_hash).to include(domain_exist: true, account_id: @account.id)
      end

      it 'returns 404 when domain is unknown and Freshdesk digest is valid' do
        unknown = 'something.freshservice.com'
        payload = freshdesk_check_domain_payload(unknown)
        digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['freshdesk_secret_key'], payload)
        get :check_domain, params: { source: 'freshdesk', domain: unknown, digest: digest }
        expect(response).to have_http_status(:not_found)
      end

      it 'returns domain missing when domain param is absent and Freshdesk digest matches remaining params' do
        payload = 'sourcefreshdesk'.chars.sort.join
        digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['freshdesk_secret_key'], payload)
        get :check_domain, params: { source: 'freshdesk', digest: digest }
        result_hash = JSON.parse(response.body).symbolize_keys
        expect(result_hash[:error]).to eq('Domain parameter missing')
      end

      it 'returns authorization failure when Freshdesk digest is invalid' do
        payload = freshdesk_check_domain_payload(@account.full_domain)
        bogus_digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), 'not-the-fdadmin-api-secret', payload)
        get :check_domain, params: { source: 'freshdesk', domain: @account.full_domain, digest: bogus_digest }
        expect(response).to have_http_status(:ok)
        result_hash = JSON.parse(response.body).symbolize_keys
        expect(result_hash[:message]).to eq(Fdadmin::ApiCallConstants::AUTHORIZATION_HEAD_FAILED_MESSAGE)
      end
    end

    it 'should Fetch task-usage' do
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(true))
      allow_any_instance_of(Account).to receive_message_chain(:current_instance, :cloned?).and_return(false)
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({id: 1, task_limit: 5000}))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{name: 'Alert Preferences', id: 124}]} }))
      get :task_usage, params: { source: 'marketplace_v2', account_id:@account, domain: @account.full_domain, digest: @digest }
      expect(response).to be_successful
    end

    it 'should not Fetch task-usage' do
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({}))
      get :task_usage, params: { source: 'marketplace_v2', account_id:@account, domain: @account.full_domain, digest: @digest }
      expect(response).to have_http_status(:not_found)
    end

    it 'should Fetch task-usage for without subscription trial' do
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(true))
      allow_any_instance_of(Account).to receive_message_chain(:current_instance, :cloned?).and_return(false)
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({id: 1, task_limit: 5000, plan_id: 'freshworks_trial'}))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{name: 'Alert Preferences', id: 124}]} }))
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      get :task_usage, params: { source: 'marketplace_v2', account_id:@account, domain: @account.full_domain, digest: @digest }
      expect(response).to be_successful
    end

    it 'should Fetch task-usage for without workato trial' do
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(true))
      allow_any_instance_of(Account).to receive_message_chain(:current_instance, :cloned?).and_return(false)
      allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return({id: 1, task_limit: 5000,  current_billing_period_start: Time.now.end_of_day.utc + 1.day, current_billing_period_end: Time.now.end_of_day.utc + 2.days}))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{name: 'Alert Preferences', id: 124}]} }))
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      get :task_usage, params: { source: 'marketplace_v2', account_id:@account, domain: @account.full_domain, digest: @digest }
      expect(response).to be_successful
    end

    it 'retrieve account info when source is market place with valid freshid account_id' do
      get :mkp_meta_info, params: { source: 'marketplace_v2', domain: @account.full_domain, fid_account_id: @account.freshid_account_id, digest: @digest , email:@account.users.first.email }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(account_id: @account.id)
    end

    it 'returns not found error when source is market place with invalid freshid account_id' do
      get :mkp_meta_info, params: { source: 'marketplace_v2', fid_account_id: 12345, digest: @digest , email:@account.users.first.email }
      result_hash = JSON.parse(response.body).symbolize_keys
      result_hash.should include(errors: {"error" => "Record Not Found"})
      expect(response.status).to be_eql(404)
    end

  end

  context 'account info controller action for marketplace 2.0 with different account modes' do
    before do
      payload = 'sourcemarketplace_v2'.chars.sort.join
      @digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['mkp_secret_key'], payload)
    end

    shared_context 'marketplace sku information' do |action|
      it "send sku as #{action} in account info response when source is market place" do
        get :account_info, params: { source: 'marketplace_v2', account_id: @account.id, digest: @digest }
        expect(parsed_response).to include('sku' => "freshservice_#{action}")
      end
    end

    shared_context 'marketplace sku information with d42' do |action|
      it "send sku as #{action}_d42 in account info response when source is market place and d42 is enabled" do
        get :account_info, params: { source: 'marketplace_v2', account_id: @account.id, digest: @digest }
        expect(parsed_response).to include('sku' => "freshservice_#{action}_d42")
      end
    end

    context 'when account is itsm' do
      context 'without d42 feature' do
        include_context 'marketplace sku information', 'itsm'
      end

      context 'with d42 feature enabled' do
        before do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        include_context 'marketplace sku information with d42', 'itsm'
      end
    end

    context 'when account is msp', account_mode: :msp do
      context 'without d42 feature' do
        include_context 'marketplace sku information', 'msp'
      end

      context 'with d42 feature enabled (should remain unchanged)' do
        before do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        include_context 'marketplace sku information', 'msp'
      end
    end
  end

  describe 'account controller actions for the source is default' do
    it 'send account info when source is default and digest token is valid' do
      payload = 'sourcedefault'.chars.sort.join
      @digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['mkp_secret_key'], payload)
      get :account_info, params: { source: 'default', account_id: @account.id, digest: @digest }
      expect(response.status).to be_eql(200)
      expected_hash = {name: @account.name, full_domain: @account.full_domain, support_email: @account.admin_email, state: @account.subscription&.state, reply_emails: @account.all_email_configs.pluck(:reply_email)}
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash).to match(expected_hash)
    end
  end

  describe 'Fetch agents details' do
    it 'Fetch agents details for it agents' do
      @account.enable_er_fw_support_mode!
      put :fetch_agents_and_invoice_emails, params: { account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff" }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash[:full_time_it_agents]).to be > 0
      expect(result_hash[:full_time_business_agents]).to eq(0)
      expect(result_hash[:it_agents_detail]&.count).to be > 0
      expect(result_hash[:business_agents_detail]&.count).to eq(0)
      expect(result_hash[:full_time_it_fs_support_agents]).to eq(0)
    end

    it 'Fetch agents details for it agents' do
      @account.enable_er_fw_support_mode!
      allow_any_instance_of(Fdadmin::AccountsController).to receive(:show_agent_count?).and_return(false)
      put :fetch_agents_and_invoice_emails, params: { account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff" }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash[:full_time_it_fs_support_agents]).to eq(0)
    end

    it 'Fetch agents details for business agents' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      put :fetch_agents_and_invoice_emails, params: { account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff" }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash[:full_time_it_agents]).to eq(0)
      expect(result_hash[:full_time_business_agents]).to be > 0
      expect(result_hash[:it_agents_detail]&.count).to eq(0)
      expect(result_hash[:business_agents_detail]&.count).to be > 0
    end

    it 'Fetch agents details for copilot agents' do
      freddy_role = create_role({ name: "Test Role #{(Time.now.to_f * 1000).to_i}", privilege_list: [:manage_tickets, :freddy_co_pilot, :ticket_summary_generator, :ai_solution_article_generator, :ai_writing_assistant, :reply_suggester, :ticket_field_suggester, :similar_incident_suggester, :ai_freddy_insights] })
      workspace = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:active], primary: false})
      workspace.save!
      ws_info = {
            workspace_info: [
              { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: freddy_role.id, role_type: 2  }] }
            ]
          }
      add_test_esm_agent(@account, ws_info)
      add_test_esm_agent(@account, ws_info)
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      put :fetch_agents_and_invoice_emails, params: { account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff" }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash[:full_time_it_agents]).to eq(0)
      expect(result_hash[:full_time_business_agents]).to be > 0
      expect(result_hash[:it_agents_detail]&.count).to eq(0)
      expect(result_hash[:business_agents_detail]&.count).to be > 0
      expect(result_hash[:copilot_agents_detail]&.count).to be > 0
    end

    it 'Fetch agents details for copilot agents with archived workspace' do
      freddy_role = create_role({ name: "Test Role #{(Time.now.to_f * 1000).to_i}", privilege_list: [:manage_tickets, :freddy_co_pilot, :ticket_summary_generator, :ai_solution_article_generator, :ai_writing_assistant, :reply_suggester, :ticket_field_suggester, :similar_incident_suggester, :ai_freddy_insights] })
      workspace = create_workspace({name: "ws #{(Time.now.to_f * 1000).to_i}", state: Workspace::WORKSPACE_STATE[:archived], primary: false})
      workspace.save!
      ws_info = {
            workspace_info: [
              { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: freddy_role.id, role_type: 2  }] }
            ]
          }
      agent1 = add_test_esm_agent(@account, ws_info)
      agent2 = add_test_esm_agent(@account, ws_info)
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      put :fetch_agents_and_invoice_emails, params: { account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff" }
      result_hash = JSON.parse(response.body).symbolize_keys
      expect(result_hash[:full_time_it_agents]).to eq(0)
      expect(result_hash[:full_time_business_agents]).to be > 0
      expect(result_hash[:it_agents_detail]&.count).to eq(0)
      expect(result_hash[:business_agents_detail]&.count).to be > 0
      archived_workspace_users = result_hash[:copilot_agents_detail].select { |agent_hash| [agent1.email, agent2.email].include?(agent_hash[:email]) }
      expect(archived_workspace_users.count).to be(0)
    end
  end

  context 'UBX Currency switch cases' do
    def ubx_response(success = true)
      response = OpenStruct.new
      response.body = "{\"success\": #{success}, \"subscription\": {} #{success ? '' : ",\"message\": \"Failed due to some reasons.\""}}"
      response.code = success ? 200 : 400
      response
    end

    before(:each) do
      subscription = @account.subscription
      subscription.set_billing_params('USD')
      subscription.save
    end

    it 'should switch currency through UBX' do
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(ubx_response)
      post :change_currency, params: { new_currency: "EUR", account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {} }
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body).dig('status')).to be_eql('success')
      expect(@account.subscription.reload.currency_name).to be_eql('EUR')
    end

    it 'should switch currency' do
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(ubx_response)
      post :change_currency, params: { new_currency: "EUR", account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {} }
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body).dig('status')).to be_eql('success')
      expect(JSON.parse(response.body).dig('message')).to be_eql('Currency Migration Successful')
      expect(@account.subscription.reload.currency_name).to be_eql('EUR')
    end

    it 'should switch currency in case of addon not found CB from ubx' do
      subscription_hash = OpenStruct.new('code': 200)
      subscription_hash.body = {'subscription':{'billing_period':1, 'plan_free_quantity':0, 'failed_addons':[{'id': 'itil_modules_v3', 'quantity':1, 'failure_code': 'ADDON_NOT_FOUND_FOR_NEW_CURRENCY'}]}}.to_json
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(subscription_hash)
      post :change_currency, params: { new_currency: "EUR", account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {} }
      expect(JSON.parse(response.body).dig('status')).to be_eql('notice')
      expect(JSON.parse(response.body).dig('message')).to be_eql('Addon(s) not found in new currency(EUR):itil_modules_v3')
      expect(@account.subscription.reload.currency_name).to be_eql('EUR')
    end

    it 'should switch currency in case of group_id is missing in CB from ubx' do
      subscription_hash = OpenStruct.new('code': 200)
      subscription_hash.body = {'subscription':{'billing_period':1, 'currency_code': 'EUR', 'plan_free_quantity':0, 'failed_addons': [{'id': 'itil_modules_v3', 'quantity':1, 'failure_code': 'ADDON_GROUP_ID_NOT_FOUND'}]}}.to_json
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(subscription_hash)
      post :change_currency, params: { new_currency: "EUR", account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {} }
      expect(@account.subscription.reload.currency_name).to be_present
    end

    it 'should not switch currency in case of error in UBX' do
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(ubx_response(false))
      post :change_currency, params: { new_currency: "EUR", account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {} }
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body).dig('status')).to be_eql('notice')
      expect(@account.subscription.reload.currency_name).to be_eql('USD')
    end

    it 'should return error if existing currency is selected' do
      post :change_currency, params: { new_currency: "USD", account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {} }
      expect(JSON.parse(response.body).dig('status')).to be_eql('error')
    end

    it 'should return error if invalid currency is selected' do
      post :change_currency, params: { new_currency: "INVALID", account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {} }
      expect(JSON.parse(response.body).dig('status')).to be_eql('error')
    end

    it 'should set customer id and ubx subscription id to nil after successfull currency migration' do
      subscription = @account.subscription
      subscription.attributes = { customer_id: Faker::Number.number(digits: 10), ubx_subscription_id: Faker::Number.number(digits: 10) }
      subscription.save(validate: false)
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(ubx_response)
      post :change_currency, params: { new_currency: "EUR", account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {} }
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body).dig('status')).to be_eql('success')
      expect(subscription.reload.currency_name).to be_eql('EUR')
      expect(subscription.customer_id).to be(nil)
      expect(subscription.ubx_subscription_id).to be(nil)
      expect(@account.ubx_vendor_id_from_cache).to be(nil)
    end

    it 'should have nil for allowed_for_esm_addon_list' do
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
      response_data = JSON.parse(response.body)
      expect(response_data['subscription']['plan_name']).to be_eql(Billing::Constants::ALLOWED_SUBSCRIPTION_PLANS[1])
      expect(response_data['account_mode']).to be_eql(Billing::Constants::SERVICE_DESK_ACCOUNT)
      response_data['allowed_for_esm_addon_list'].should be_eql("")
    end

    it 'When susbcription is not in pro/ent plan allowed_for_esm_addon_list should show appropriate error' do
      subscription = @account.subscription
      subscription.subscription_plan_id = 12
      subscription.save(validate: false)
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
      response_data = JSON.parse(response.body)
      expect(response_data['subscription']['plan_name']).to_not be_eql(Billing::Constants::ALLOWED_SUBSCRIPTION_PLANS[1])
      expect(response_data['account_mode']).to be_eql(Billing::Constants::SERVICE_DESK_ACCOUNT)
      response_data['allowed_for_esm_addon_list'].should be_eql('Account is not on Pro/Enterprise plan')
    end
  end

  describe 'Account mode cases' do
    it 'should return msp mode account', account_mode: 'msp' do
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
      response_data = JSON.parse(response.body)
      expect(response_data['account_mode']).to be_eql('FreshService for MSPs')
    end

    it 'should return multi-account msp mode' do
      allow_any_instance_of(Account).to receive(:multi_account_msp_enabled?).and_return(true)
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
      response_data = JSON.parse(response.body)
      expect(response_data['account_mode']).to be_eql('Multi-Account MSP Mode (legacy)')
    end

    it 'should return single-account msp mode' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
      response_data = JSON.parse(response.body)
      expect(response_data['account_mode']).to be_eql('Single Account MSP Mode (legacy)')
    end
  end

  describe 'Instance list cases' do
    let(:current_account) { Account.current }
    let(:parent_account) { Account.current }
    let(:current_instance) {  Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' }) }

    before do
      Account.current.system_user_from_cache.make_current
      allow(controller).to receive(:current_account).and_return(current_account)
      allow(controller).to receive(:allowed_to_access?).and_return(true)
      Account.current.features.instance_management.create
      Account.current.features.instance_management_enable.create
      allow_any_instance_of(Account).to receive(:current_instance).and_return(current_instance)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
    end

    it 'should get the list of instance count' do
      key = format(Redis::RedisKeys::IM_CLONE_LIMIT, account_id: Account.current.id)
      $redis_others.set(key, 2)
      account1_attrs = Account.current.attributes.merge(id: Faker::Number.number(digits: 4), full_domain: "batman.freshservice.com")
      Account.upsert(account1_attrs)
      account1 = Account.fetch_by_id(account1_attrs['id'])
      account2_attrs = Account.current.attributes.merge(id: Faker::Number.number(digits: 4), full_domain: "batman2.freshservice.com")
      Account.upsert(account2_attrs)
      account2 = Account.fetch_by_id(account2_attrs['id'])
      InstanceManagement::ClonedInstance.where(cloned_account_id: account1.id).destroy_all
      InstanceManagement::ClonedInstance.where(cloned_account_id: account2.id).destroy_all
      InstanceManagement::ClonedInstance.upsert({ source_account_id: Account.current.id, cloned_account_id: account1.id, name: 'Prod', status: 'completed' })
      InstanceManagement::ClonedInstance.upsert({ source_account_id: Account.current.id, cloned_account_id: account2.id, name: 'Prod', status: 'completed' })
      allow(Sharding).to receive(:select_shard_of).and_yield
      result = Object.new.extend(Fdadmin::AccountsControllerMethods).send(:get_instance_list)
      expect(result[:instance_count]).to be_eql(2)
      allow_any_instance_of(Account).to receive(:current_instance).and_return(nil)
      result = Object.new.extend(Fdadmin::AccountsControllerMethods).send(:get_instance_list)
      expect(result).to be_eql({})
    ensure
      account2.delete
      account1.delete
    end

    it 'should return empty hash if the feature is not enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      result = Object.new.extend(Fdadmin::AccountsControllerMethods).send(:get_instance_list)
      expect(result).to be_eql({})
    end
  end

  describe 'multi_acc_msp_summary should return only ma msp accounts' do
    it 'should skip the non ma msp accounts in peer accounts' do
      allow(Account).to(receive(:find).and_return(@account))
      allow(@account).to(receive(:multi_account_msp_enabled?).and_return(true, false))
      allow_any_instance_of(Account).to(receive(:organisation).and_return(Organisation.new))
      allow_any_instance_of(Organisation).to(receive(:org_accounts).and_return([OrgAccount.new]))
      allow_any_instance_of(OrgAccount).to(receive(:account_id).and_return(@account.id))
      get :multi_acc_msp_summary, params: { account_id: @account.id, name_prefix: "fdadmin_", path_prefix: nil }
      expect(response.status).to be_eql(200)
    end

    it 'should get only the ma msp accounts in peer accounts' do
      allow_any_instance_of(Account).to(receive(:multi_account_msp_enabled?).and_return(true))
      allow_any_instance_of(Account).to(receive(:organisation).and_return(Organisation.new))
      allow_any_instance_of(Organisation).to(receive(:org_accounts).and_return([OrgAccount.new]))
      allow_any_instance_of(OrgAccount).to(receive(:account_id).and_return(@account.id))
      get :multi_acc_msp_summary, params: { account_id: @account.id, name_prefix: "fdadmin_", path_prefix: nil }
      expect(response.status).to be_eql(200)
    end
  end

  describe 'Sidekiq BG Blacklist' do

    context 'When existing queues are present' do

      before :each do
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:sidekiq] = ["default1"]
        account_additional_settings.save
      end

      it 'should append to existing queues if append param is present' do
        post :blacklist_bg, params: { blacklist_sidekiq_queues: 'default2', account_id: @account.id, append: true, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:sidekiq]).to match_array(%w(default1 default2))
      end

      it 'should not append to existing queues if append param is not present' do
        post :blacklist_bg, params: { blacklist_sidekiq_queues: 'default2', account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:sidekiq]).to match_array(["default2"])
      end
    end

    context 'when there are no existing queues present' do

      before :each do
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:sidekiq] = nil
        account_additional_settings.save
      end

      it 'should blacklist the queue if append param is present' do
        post :blacklist_bg, params: { blacklist_sidekiq_queues: 'default2', account_id: @account.id, append: true, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:sidekiq]).to match_array(["default2"])
      end

      it 'should blacklist the queue if append param is not present' do
        post :blacklist_bg, params: { blacklist_sidekiq_queues: 'default2', account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:sidekiq]).to match_array(["default2"])
      end
    end
  end

  describe 'Sidekiq Slow Queues' do

    context 'When existing queues are present' do

      before :each do
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:sidekiq_slow] = ["default1"]
        account_additional_settings.save
      end

      it 'should append to existing queues if append param is present' do
        post :update_sidekiq_slow, params: { slow_queues: 'default2', account_id: @account.id, append: true, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:sidekiq_slow]).to match_array(%w(default1 default2))
      end

      it 'should not append to existing queues if append param is not present' do
        post :update_sidekiq_slow, params: { slow_queues: 'default2', account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:sidekiq_slow]).to match_array(["default2"])
      end

      it 'should remove existing queues if slow queues are empty' do
        post :update_sidekiq_slow, params: { slow_queues: '', account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:sidekiq_slow]).to be nil
      end
    end

    context 'when there are no existing queues present' do

      before :each do
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:sidekiq_slow] = nil
        account_additional_settings.save
      end

      it 'should blacklist the queue if append param is present' do
        post :update_sidekiq_slow, params: { slow_queues: 'default2', account_id: @account.id, append: true, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:sidekiq_slow]).to match_array(["default2"])
      end

      it 'should blacklist the queue if append param is not present' do
        post :update_sidekiq_slow, params: { slow_queues: 'default2', account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, digest: "5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4" }
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:sidekiq_slow]).to match_array(["default2"])
      end
    end
  end

  describe 'show action for accounts controller - esign_credits_remaining' do
    it 'should return signature credits remaining' do
      @account = Account.first
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, 60, 0)
      Metering::Helper.metering_method(:e_signature, :update_trans_count, :e_signature_used_transaction_count, 10, 0)
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
      account_data = JSON.parse(response.body)
      account_data.should_not be_nil
      account_data['esign_credits_remaining'].should be_eql(50)
    end
  end

  describe 'show action for accounts controller - er_fw_support_mode' do
    it 'should return fw support mode details' do
      @account = Account.first
      allow_any_instance_of(Account).to receive(:er_fw_support_mode?).and_return(true)
      allow_any_instance_of(Account).to receive(:organisation).and_return(instance_double('Organisation', domain: 'https://example.com'))
      get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
      account_data = JSON.parse(response.body)
      expect(account_data.keys).to include('support_agent_configurations', 'support_agents')
    end
  end

  describe '#toggle_premium_support - action' do
    it 'enable premium support flag' do
      @account = Account.fetch_by_id(@account.id).make_current
      put :toggle_premium_support, params: { account_id: @account.id, enable_premium_support: '1', subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: '5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4' }
      account_data = JSON.parse(response.body)
      account_data.should_not be_nil
      account_data['status'].should be_eql('success')
    end

    it 'disable premium support flag' do
      put :toggle_premium_support, params: { account_id: @account.id, enable_premium_support: '0', subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: '5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4' }
      account_data = JSON.parse(response.body)
      account_data.should_not be_nil
      account_data['status'].should be_eql('success')
    end

    it 'premium support flag not updated' do
      allow_any_instance_of(AccountAdditionalSettings).to receive(:update_additional_settings).and_return(false)
      put :toggle_premium_support, params: { account_id: @account.id, enable_premium_support: '0', subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: '5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4' }
      account_data = JSON.parse(response.body)
      account_data.should_not be_nil
      account_data['status'].should be_eql('notice')
    end
  end

  describe '#toggle_banner - flag' do
    it 'enable payment due banner' do
      @account = Account.fetch_by_id(@account.id).make_current
      put :toggle_banner, params: { account_id: @account.id, account_name: @account.name, enable_banner: '1', subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: '5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4' }
      expect(@account.reload.account_additional_settings_from_cache&.additional_settings[:pmt_banner_enabled]).to be_truthy
    end

    it 'disable payment due banner' do
      put :toggle_banner, params: { account_id: @account.id, account_name: @account.name, enable_banner: '0', subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: '5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4' }
      expect(@account.reload.account_additional_settings_from_cache&.additional_settings[:pmt_banner_enabled]).to be_falsy
    end

    it 'redis key should be remved while enabling payment due banner' do
      @account.set_redis_key(:pmt_banner_disable)
      expect(@account.reload.pmt_due_banner_disabled?).to be_truthy
      put :toggle_banner, params: { account_id: @account.id, account_name: @account.name, enable_banner: '1', subdomain: 'fsopspoduseast1', name_prefix: 'fdadmin_', path_prefix: nil, account: {}, digest: '5131485a0f3bada04db0931aa8916c6b63d29da94fb01b9263d1dac53a94d3d4' }
      expect(@account.reload.pmt_due_banner_disabled?).to be_falsy
    end
  end

  describe 'POST /fdadmin/account_tools/update_account_shoryuken_queues' do

    let(:common_params) do
      {
        subdomain: 'fsopspoduseast1',
        name_prefix: 'fdadmin_',
        path_prefix: nil,
        digest: 'c81e4f715b1723948d8d56249015ec3698ea087d8cf6aa91a8b803ab526f16ff',
        account_id: @account.id
      }
    end

    context 'When existing queues are present' do

      before :each do
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:shoryuken_queues] = ["default1"]
        account_additional_settings.save
      end

      it 'should update the existing queues list' do
        post :update_account_shoryuken_queues, params: common_params.merge({ shoryuken_queues: 'default1,default2' })
        expect(:shoryuken_queues).to be_present
        expect(:shoryuken_queues).to_not be_nil
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:shoryuken_queues]).to match_array(%w(default1 default2))
      end

      it 'should remove the queues if shoryuken_queues param is empty' do
        post :update_account_shoryuken_queues, params: common_params.merge({ shoryuken_queues: '' })
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:shoryuken_queues]).to be_nil
      end
    end

    context 'when there are no existing queues present' do

      before :each do
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:shoryuken_queues] = nil
        account_additional_settings.save
      end

      it 'should create a shoryuken queues list and add to it' do
        post :update_account_shoryuken_queues, params: common_params.merge({ shoryuken_queues: 'default2' })
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        expect(account_additional_settings.additional_settings[:shoryuken_queues]).to match_array(%w(default2))
      end
    end

    context 'Error received when saving in db' do
      before do
        account_additional_settings = @account.account_additional_settings_from_cache
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(account_additional_settings)
        allow(account_additional_settings).to receive(:save).and_return(false)
      end

      it 'should return error when saving in db' do
        post :update_account_shoryuken_queues, params: common_params.merge({ shoryuken_queues: 'default2' })
        result_hash = JSON.parse(response.body).symbolize_keys
        result_hash.should include(status: "error")
      end
    end

    context 'When the account is in suspended state' do
      before do
        account_subscription = @account.subscription
        account_subscription.state = 'suspended'
        account_subscription.save
      end

      it 'should return global plan when account is in suspended state' do
        post :update_account_shoryuken_queues, params: common_params.merge({ shoryuken_queues: 'default2' })
        result_hash = JSON.parse(response.body).symbolize_keys
        result_hash.should include(status: "success", account_queue_plans: ["global"])
      end
    end

    context 'Return account plan as slow when the queue in the parameter is added to slow queue' do
      before do
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:sidekiq_slow] = ["default2"]
        account_additional_settings.save
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(account_additional_settings)
      end

      it 'should return slow for the account plan when the queue is in slow queue list' do
        post :update_account_shoryuken_queues, params: common_params.merge({ shoryuken_queues: 'default2' })
        result_hash = JSON.parse(response.body).symbolize_keys
        result_hash.should include(status: "success", account_queue_plans: ["slow"])
      end
    end

    context 'Return account plan as slow and trial when the queue in the parameter is added to slow queue and account already has shoryuken queues' do
      before do
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:sidekiq_slow] = ["default2"]
        account_additional_settings.save
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(account_additional_settings)
      end

      it 'should return both slow and trial when account has shoryuken slow queue and shoryuken queues' do
        post :update_account_shoryuken_queues, params: common_params.merge({ shoryuken_queues: '*' })
        result_hash = JSON.parse(response.body).symbolize_keys
        result_hash.should include(status: "success", account_queue_plans: %w(slow trial))
      end
    end

    context 'List all account shoryuken_queues' do
      before do
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:shoryuken_queues] = ["default2"]
        account_additional_settings.save
        allow_any_instance_of(Account).to receive(:account_additional_settings_from_cache).and_return(account_additional_settings)
      end

      it 'should return both slow and trial when account has shoryuken slow queue and shoryuken queues' do
        post :show_account_shoryuken_queues, params: common_params
        result_hash = JSON.parse(response.body).symbolize_keys
        result_hash.should include(status: "success", plan: "trial", account_shoryuken_queues: ["default2"])
      end
    end

    context 'When account is free' do
      before do
        allow_any_instance_of(Subscription).to receive(:free?).and_return(true)
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:shoryuken_queues] = ["default2"]
        account_additional_settings.save
      end
      it 'should return shoryuken queues and account plan as free' do
        post :show_account_shoryuken_queues, params: common_params
        result_hash = JSON.parse(response.body).symbolize_keys
        result_hash.should include(status: "success", plan: "free", account_shoryuken_queues: ["default2"])
      end
    end

    context 'When account is active' do
      before do
        account_subscription = @account.subscription
        account_subscription.state = Subscription::ACTIVE
        account_subscription.subscription_plan = SubscriptionPlan.find_by(name: 'Growth')
        account_subscription.save
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:shoryuken_queues] = ["default2"]
        account_additional_settings.save
      end

      it 'should return shoryuken queues and account plan as paid' do
        post :show_account_shoryuken_queues, params: common_params
        result_hash = JSON.parse(response.body).symbolize_keys
        result_hash.should include(status: "success", plan: "paid", account_shoryuken_queues: ["default2"])
      end
    end

    context 'When account is active and premium' do
      before do
        account_subscription = @account.subscription
        account_subscription.state = Subscription::ACTIVE
        account_subscription.subscription_plan = SubscriptionPlan.find_by(name: 'Enterprise')
        account_subscription.save
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:shoryuken_queues] = ["default2"]
        account_additional_settings.save
      end

      it 'should return shoryuken queues and account plan as paid' do
        post :show_account_shoryuken_queues, params: common_params
        result_hash = JSON.parse(response.body).symbolize_keys
        result_hash.should include(status: "success", plan: "premium", account_shoryuken_queues: ["default2"])
      end

      after do
        account_subscription = @account.subscription
        account_subscription.state = Subscription::TRIAL
        account_subscription.subscription_plan = SubscriptionPlan.find_by(name: 'Enterprise')
        account_subscription.save
        account_additional_settings = @account.account_additional_settings_from_cache.reload
        account_additional_settings.additional_settings[:shoryuken_queues] = []
        account_additional_settings.save
      end
    end
  end

  context 'fetch asset details' do
    context 'd42 assets units' do
      before do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_return({total_itim_consumed: 100, total_itim_count_including_free_and_paid: 1500})
      end

      it 'should have assets detail for d42 assets units TC-61807587' do
        get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
        response_data = JSON.parse(response.body)
        expect(response_data['subscription']['plan_name']).to be_eql(Billing::Constants::ALLOWED_SUBSCRIPTION_PLANS[1])
        expect(response_data['assets']['provider']).to be_eql('Freshservice ITAM (D42)')
        expect(response_data['assets']['subscribed']).to be_eql(1500)
        expect(response_data['assets']['total']).to be_eql(100)
      end
    end

    context 'native itam asset units' do
      before do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      end

      it 'should have assets detail for native itam asset units' do
        get :show, params: { account_id: @account.id, id: "show", subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
        response_data = JSON.parse(response.body)
        expect(response_data['subscription']['plan_name']).to be_eql(Billing::Constants::ALLOWED_SUBSCRIPTION_PLANS[1])
        expect(response_data['assets']['provider']).to be_eql('ITAM - Classic')
        expect(response_data['assets']['subscribed']).to be_eql(account.itil_subscription.asset_limit)
        expect(response_data['assets']['total']).to be_eql(account.itil_subscription.total_assets)
      end
    end
  end

  describe '#build_fs_support_configurations' do
    let(:account) { instance_double('Account') }
    let(:freshworks_support) { instance_double('FreshworksSupport', access_end_date: Time.current, active?: true, workspace_ids: [1, 2], workspace_wide_role_ids: [3, 4], account_wide_role_ids: [5, 6]) }
    let(:workspaces) { { 1 => { name: 'Workspace 1' }, 2 => { name: 'Workspace 2' } } }
    let(:roles) do
      [
        double('Role', id: 3, name: 'Workspace Role-1'),
        double('Role', id: 4, name: 'Workspace Role-2'),
        double('Role', id: 5, name: 'Account Role-1'),
        double('Role', id: 6, name: 'Account Role-2')
      ]
    end

    before do
      allow(account).to receive(:freshworks_support).and_return(freshworks_support)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:organisation).and_return(instance_double('Organisation', domain: 'example.com'))
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(workspaces)
      allow(account).to receive(:roles_from_cache).and_return(roles)
      allow(AppConfig).to receive(:[]).with('fs_support_agent').and_return({ 'create_service_catalog_link' => 'https://approval-link.com' })
    end

    it 'returns the correct configuration for Freshworks Support' do
      result = controller.send(:build_fs_support_configurations, account)
      expect(result).to eq(
                          workspaces: ['Workspace 1', 'Workspace 2'],
                          workspaces_roles: ['Workspace Role-1', 'Workspace Role-2'],
                          account_roles: ['Account Role-1', 'Account Role-2'],
                          expires_at: freshworks_support.access_end_date,
                          active: true,
                          approval_link: "#{AppConfig['fs_support_agent']['create_service_catalog_link']}",
                          login_link: 'https://example.com/login/support'
                        )
    end

    it 'calls fetch_workspaces, fetch_workspace_roles, and fetch_account_roles methods' do
      expect(controller).to receive(:fetch_workspaces).with(account).and_call_original
      expect(controller).to receive(:fetch_workspace_roles).with(account).and_call_original
      expect(controller).to receive(:fetch_account_roles).with(account).and_call_original

      controller.send(:build_fs_support_configurations, account)
    end

    it 'returns default values when freshworks_support is nil' do
      allow(account).to receive(:freshworks_support).and_return(nil)

      result = controller.send(:build_fs_support_configurations, account)

      expect(result).to eq(
                          workspaces: [],
                          workspaces_roles: [],
                          account_roles: [],
                          expires_at: nil,
                          active: false,
                          approval_link: "#{AppConfig['fs_support_agent']['create_service_catalog_link']}",
                          login_link: 'https://example.com/login/support'
                        )
    end
  end
  it 'returns an empty array when freshworks_support is nil' do
    allow(account).to receive(:freshworks_support).and_return(nil)
    result = controller.send(:fetch_workspaces, account)
    expect(result).to eq([])
  end

  it 'returns the email addresses of support agents' do
    result = controller.send(:get_support_agents, @account)
    expect(result).to eq([])
  end

  context 'addons list' do
    context 'when addons are present' do
      before do
        # create addon mappings for account
        Subscription::AddonMapping.create(subscription_id: @account.subscription.id, subscription_addon_id: Subscription::Addon.find_by(name: 'Freddy Copilot').id, quantity: 1)
      end

      it 'returns the addons list with addons details', testId: %w(61822745 61822746 61822749 61822750 61822751 61822753 61822754) do
        get :addons_list, params: { account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
        expect(response.status).to eq(200)
        result_hash = JSON.parse(response.body).symbolize_keys
        aggregate_failures 'addon response structure' do
          expect(result_hash).to include({status: 'success'})
          expect(result_hash[:addons]).to be_an(Array)
          expect(result_hash[:addons].first['name']).to be_present
          expect(result_hash[:addons].first['amount']).to be_present
          expect(result_hash[:addons].first['quantity']).to be_present
          expect(result_hash[:addons].first['renewal_period']).to be_present
          expect(result_hash[:addons].first['addon_type']).to be_present
        end
      end
    end

    context 'when no addons are present' do
      it 'returns the addons list with empty array', testId: '61822755' do
        get :addons_list, params: { account_id: @account.id, subdomain: "fsopspoduseast1", name_prefix: "fdadmin_", path_prefix: nil, account: {}, digest: "e361a0c56082d7600c939d4d727580a1dca62039e734bf40f2e6a49e6355b5ab" }
        expect(response.status).to eq(200)
        result_hash = JSON.parse(response.body).symbolize_keys
        expect(result_hash).to include({status: 'success'})
        expect(result_hash[:addons]).to be_empty
      end
    end
  end

end
