# frozen_string_literal: true
require 'spec_helper'
load 'spec/support/marketplace_helper.rb'

describe Admin::Marketplace::InstalledExtensionsController do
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

  describe "GET new_configs" do
    it "gets the extension configs" do
      allow(controller).to receive(:extension_has_config?).and_return(true)
      allow(controller).to receive(:extension_details).and_return(extension_details)
      get :new_configs, params: { extension_id: 1, version_id: 1 }
      expect(controller.instance_variable_get("@configs_url")).to eq(extension_details.body["configs_url"])
    end
  end

  describe "GET edit_configs" do
    it "gets the account configs" do
      # url_params = { extension_id: "1", version_id: "1" }
      allow(controller).to receive(:extension_has_config?).and_return(true)
      allow(controller).to receive(:extension_details).and_return(extension_details)
      allow(controller).to receive(:account_configs).and_return(account_configs)
      get :edit_configs, params: { extension_id: 1, version_id: 1 }
      expect(controller.instance_variable_get("@configs_url")).to eq(extension_details.body["configs_url"])
      expect(controller.instance_variable_get("@configs")).to eq(account_configs.body)
    end
  end

  describe "POST install" do
    it "installs the extension" do
      allow(controller).to receive(:extension_details).and_return(extension_details)
      allow(controller).to receive(:fetch_tokens).and_return(fetch_tokens)
      allow(controller).to receive(:install_extension).and_return(success_response)
      post :install, params: { extension_id: 1, version_id: 1, configs: nil }
      expect(response.body).to eq(success_response.body)
      expect(response.status).to eq(200)
    end

    it "installs the extension and seed the workflow for app" do
      stub_request(:get, "#{MarketplaceConfig::ACC_API_URL}/product/#{MarketplaceConfig::TENANT_ID}/account/#{@account.id}/extensions//configurations.json?include=secure_iparams").
      to_return(body: { is_wf_toggle_enabled: true }.to_json, headers: { content_type: 'application/json' }, status: 200)
      allow(controller).to receive(:extension_details).and_return(orch_old_app_extension_details)
      allow(controller).to receive(:fetch_tokens).and_return(fetch_tokens)
      allow(controller).to receive(:install_extension).and_return(success_response)
      @account.add_feature(:workflow_orchestration)
      @account.add_feature(:service_catalog)
      post :install, params: { extension_id: 1, configs: nil }
      expect(response.body).to eq(success_response.body)
      expect(response.status).to eq(200)
    end
    it "should throw error while installing the extension" do
      fetch_token = error_status
      allow(controller).to receive(:extension_details).and_return(extension_details)
      allow(controller).to receive(:fetch_tokens).and_return(FreshRequest::Response.new(fetch_token))
      post :install, params: {extension_id: 1, version_id: 1, configs: nil}
      expect(response.status).to eq(500)
    end
    it "installs the extension with paid apps" do
      allow(controller).to receive(:extension_details).and_return(extension_details)
      allow(controller).to receive(:fetch_tokens).and_return(fetch_tokens)
      allow(controller).to receive(:install_extension).and_return(success_response)
      allow(controller).to receive(:paid_app?).and_return(success_response)
      post :install, params: { extension_id: 1, version_id: 1, configs: nil }
      expect(response.body).to eq(success_response.body)
      expect(response.status).to eq(200)
    end
  end

  describe "PUT reinstall" do
    before(:each) do
      allow(controller).to receive(:version_details).and_return(version_details)
      allow(controller).to receive(:installed_extension_details).and_return(extension_details)
      allow(controller).to receive(:extension_details).and_return(extension_details)
    end
    it "reinstalls the extension" do
      allow(controller).to receive(:fetch_tokens).and_return(fetch_tokens)
      allow(controller).to receive(:update_extension).and_return(success_response)
      put :reinstall, params: { extension_id: 1, version_id: 1, configs: account_configs.body }
      expect(response.body).to eq(success_response.body)
      expect(response.status).to eq(200)
    end
    # This case is invalid as the token update happens when the settings page is open.. Hence, we won't be fetching tokens when we reinstall
    # it "Should throw error while reinstalling the extension" do
    #   fetch_token = error_status
    #   allow(controller).to receive(:fetch_tokens).and_return(FreshRequest::Response.new(fetch_token))
    #   put :reinstall, {extension_id: 1, version_id: 1, configs: account_configs.body}
    #   expect(response.status).to eq(500)
    # end
  end

  describe "PUT enable" do
    it "reinstalls the extension" do
      allow(controller).to receive(:update_extension).and_return(success_response)
      allow(controller).to receive(:extension_details).and_return(extension_details)
      put :enable, params: { extension_id: 1, version_id: 1 }
      expect(response.body).to eq(success_response.body)
      expect(response.status).to eq(200)
    end
  end

  describe "PUT disable" do
    it "reinstalls the extension" do
      allow(controller).to receive(:update_extension).and_return(success_response)
      allow(controller).to receive(:extension_details).and_return(extension_details)
      put :disable, params: { extension_id: 1, version_id: 1 }
      expect(response.body).to eq(success_response.body)
      expect(response.status).to eq(200)
    end
  end

  describe "PUT update_config" do
    it "updates configs of the extension" do
      allow(controller).to receive(:update_extension).and_return(success_response)
      allow(controller).to receive(:extension_details).and_return(extension_details)
      put :update_config, params: { extension_id: 1, version_id: 1, :configs => {:oauth_configs => "123"}  }
      expect(response.body).to eq(success_response.body)
      expect(response.status).to eq(200)
    end
  end

  describe "DELETE uninstall" do
    it "deletes the extension" do
      allow(controller).to receive(:extension_details).and_return(extension_details)
      allow(controller).to receive(:uninstall_extension).and_return(success_response)
      delete :uninstall, params: { extension_id: 1 }
      expect(response.body).to eq(success_response.body)
      expect(response.status).to eq(200)
    end
  end

  describe "GET oauth_install" do
    it "redirects to oauth service" do
      get :oauth_install, params: { extension_id: 1, version_id: 2 }
      JSON.parse(response.body)["redirect_url"].should_not be_nil
    end

    it "redirects to oauth service on editing oauth app" do
      allow(controller).to receive(:extension_details).and_return(extension_details)
      get :edit_oauth_configs, params: { extension_id: 1, version_id: 2 }
      JSON.parse(response.body)["redirect_url"].should_not be_nil
    end

  end

  describe "GET oauth_callback" do
    it "produces error when code is not available after unsuccessful oauth" do
      get :oauth_callback, params: { extension_id: 1, version_id: 1}
      response.should redirect_to('/integrations/applications')
    end

    it "produces error when code is not available after unsuccessful oauth" do
      get :oauth_callback, params: { extension_id: 1, version_id: 1,is_reauthorize: true}
      response.should redirect_to('/integrations/applications')
    end

    it "redirects to integrations applications page" do
      allow(controller).to receive(:extension_details).and_return(extension_details)
      get :oauth_callback, params: { extension_id: 1, version_id: 1, code: "123"}
      response.should redirect_to('/integrations/applications/#1_configs')
    end
  end

  describe "Oauth apps with embedded iframes" do
    it "should render iparam page of an oauth app" do
      allow(controller).to receive(:extension_details).and_return(extension_details)
      get :new_oauth_iparams, params: { extension_id: 1, version_id: 1 }
      expect(controller.instance_variable_get("@configs_page")).should_not be_nil
    end

    it "should render edit page of oauth app" do
      allow(controller).to receive(:extension_details).and_return(extension_details)
      allow(controller).to receive(:account_configs).and_return(account_configs)
      get :edit_oauth_iparams, params: { extension_id: 1, version_id: 1 }
      expect(controller.instance_variable_get("@configs_page")).should_not be_nil
      expect(controller.instance_variable_get("@configs")).to eq(account_configs.body['oauth_iparams'])
    end
  end

  describe "Should get app status" do
    it "Should fetch app status as 202" do
      res = app_status
      allow(controller).to receive(:fetch_app_status).and_return(FreshRequest::Response.new(res))
      get :app_status, params: {installed_extension_id: 1}
      expect(response.status).to eq(202)
    end

    it "should fetch app status as 200" do
      allow(controller).to receive(:fetch_app_status).and_return(success_response)
      get :app_status, params: {installed_extension_id: 1}
      expect(response.status).to eq(200)
    end
  end

  describe "Should render application configurations" do
    it "iframe_configs should return status 200" do
      allow(controller).to receive(:iframe_settings).and_return(iframe_settings)
      get :iframe_configs, params: {extension_id: 1, version_id: 1}
      expect(response.status).to eq(200)
    end

    it "should render configs page of the app" do
      allow(controller).to receive(:iframe_settings).and_return(iframe_settings)
      allow(controller).to receive(:iframe_token).and_return(true)
      get :iframe_configs, params: {extension_id: 1, version_id: 1}
      assigns(:iframe_url).should eql "https://d3h0owdjgzys62.cloudfront.net/app-assets/601c3042985729f07f60/config.html"
    end
  end


end