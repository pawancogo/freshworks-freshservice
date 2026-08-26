require 'spec_helper'
load 'spec/support/marketplace_helper.rb'

describe Admin::Marketplace::ExtensionsController do
  include MarketplaceHelper
  setup :activate_authlogic

  before_all do
    @account = create_test_account
    @user = add_test_agent(@account)
    @env = Rails.env
  end

  before(:each) do
    login_admin 
  end

  describe "GET index" do
    it "renders the extensions listing template" do
      url_params = { type: "#{Marketplace::Constants::EXTENSION_TYPE[:plug]}" }
      allow(controller).to receive(:mkp_extensions).and_return(extensions)
      allow(controller).to receive(:all_categories).and_return(all_categories)
      get :index, url_params
      expect(controller.instance_variable_get("@extensions")).to eq(extensions.body)
      expect(controller.instance_variable_get("@categories")).to eq(all_categories.body)
    end
  end
 
 describe "GET custom_apps" do
  it "renders the custom apps listing template" do 
    allow(controller).to receive(:mkp_custom_apps).and_return(custom_apps)
    get :custom_apps
    expect(controller.instance_variable_get("@extensions")).to eq(custom_apps.body)
  end
 end

  describe "GET show" do
    it "renders the extension show page" do
      url_params = { type: "#{Marketplace::Constants::EXTENSION_TYPE[:plug]}", extension_id: '1' }
      allow(controller).to receive(:extension_details).and_return(extension_details)
      allow(controller).to receive(:install_status).and_return(install_status)
      get :show, params: url_params
      expect(controller.instance_variable_get("@extension")).to eq(extension_details.body)
      expect(controller.instance_variable_get("@install_status")).to eq(install_status.body)
    end
  end

  describe "GET search" do
    it "renders the extension listing page for the searched query" do
      url_params = { type: "#{Marketplace::Constants::EXTENSION_TYPE[:plug]}", query: "google" }
      allow(controller).to receive(:search_mkp_extensions).and_return(extensions)
      allow(controller).to receive(:all_categories).and_return(all_categories)
      get :search, params: url_params
      expect(controller.instance_variable_get("@extensions")).to eq(extensions.body)
      expect(controller.instance_variable_get("@categories")).to eq(all_categories.body)
    end
  end

  describe "GET auto_suggest" do
    it "renders the auto complete suggestions" do
      url_params = { type: "#{Marketplace::Constants::EXTENSION_TYPE[:plug]}", query: "google" }
      allow(controller).to receive(:auto_suggest_mkp_extensions).and_return(auto_suggestion)
      get :auto_suggest, params: url_params
      expect(controller.instance_variable_get("@auto_suggestions")).to eq(auto_suggestion.body)
    end
  end

  describe "GET payment info" do
    it "should display message to update payment details if card details are blank" do
      subscription  = @account.subscription
      subscription.card_number = nil
      subscription.save!
      get :payment_info, params: {extension_id: 1}
      response.body.should =~ /We do not have your payment details on file. Please update them to proceed further/
    end

    it "should render button with price details" do
      subscription  = @account.subscription
      subscription.card_number = "************1111"
      Sidekiq::Testing.fake! { subscription.save! }
      allow(controller).to receive(:extension_details).and_return(paid_extension_details)
      get :payment_info, params: {extension_id: 1}
      curr_details = paid_extension_details.body['addons'].find { |data| data['currency_code'] == @account.currency_name }
      price = curr_details["price"].to_i
      addon_type = curr_details['addon_type']
      total_price = price*@account.subscription.renewal_period*(addon_type==Marketplace::Constants::ADDON_TYPES[:agent] ? @account.subscription.agent_limit : Marketplace::Constants::ACCOUNT_ADDON_APP_UNITS)
      addon_type = addon_type == 1 ? "agent" : "account"
      response.body.should =~ /#{price}/ 
      response.body.should =~ /#{addon_type}/
      response.body.should =~ /#{total_price}/
      response.body.should =~ /btn btn-default btn-primary payment-btn install-oauth-btn/
    end
  end

end