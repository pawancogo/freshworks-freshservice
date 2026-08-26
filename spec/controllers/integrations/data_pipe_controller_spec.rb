# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Integrations::DataPipeController do
	setup :activate_authlogic

	before(:each) do
    	login_admin
  	end

  	it "raise 500 error when installed_extension_id is not available " do
		resp = ["extension_id" => 1, "version_id" => 1]
		stub_request(:get, "#{MarketplaceConfig::ACC_API_URL}/product/#{MarketplaceConfig::TENANT_ID}/account/#{@account.id}/extensions.json?type=1%2C6").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		request.env["HTTP_MKP_EXTNID"] = "1"
		request.env["HTTP_MKP_VERSIONID"] = "1"
		request.env["HTTP_MKP_ROUTE"] = true
		post :router, params: {data_pipe: "1234" }, format: :json
		JSON.parse(response.body)["status"].should be_eql 500
	end

  	it "should raise exception" do
		resp = ["extension_id" => 1, "version_id" => 1, "installed_extension_id" => 1]
		stub_request(:get, "#{MarketplaceConfig::ACC_API_URL}/product/#{MarketplaceConfig::TENANT_ID}/account/#{@account.id}/extensions.json?type=1%2C6").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		request.env["HTTP_MKP_EXTNID"] = "1"
		request.env["HTTP_MKP_VERSIONID"] = "1"
		request.env["HTTP_MKP_ROUTE"] = true
		post :router, params: { data_pipe: "1234" }, format: :json
		JSON.parse(response.body)["status"].should eql(500)
	end

	it "should make an api call" do
		resp = ["extension_id" => 1, "version_id" => 1, "installed_extension_id" => 1]
		stub_request(:any, "#{MarketplaceConfig::DATA_PIPE_URL}/dp-router").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		stub_request(:get, "#{MarketplaceConfig::ACC_API_URL}/product/#{MarketplaceConfig::TENANT_ID}/account/#{@account.id}/extensions.json?type=1%2C6").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		request.env["HTTP_MKP_EXTNID"] = "1"
		request.env["HTTP_MKP_VERSIONID"] = "1"
		request.env["HTTP_MKP_ROUTE"] = true
		post :router, params: {data_pipe: {token: "1234"} }, format: :json
		JSON.parse(response.body).should eql resp
		response.status.should eql(200)
	end

	it "should return state as default when mpk version id is not null" do
		resp = ["extension_id" => 1, "version_id" => 1, "installed_extension_id" => 1]
		stub_request(:any, "#{MarketplaceConfig::DATA_PIPE_URL}/dp-router").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		stub_request(:get, "#{MarketplaceConfig::ACC_API_URL}/product/#{MarketplaceConfig::TENANT_ID}/account/#{@account.id}/extensions.json?type=1%2C6").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		request.env["HTTP_MKP_EXTNID"] = "1"
		request.env["HTTP_MKP_VERSIONID"] = "1"
		request.env["HTTP_MKP_ROUTE"] = true
		post :router, params: { data_pipe: { token: "1234"}}, format: :json
		JSON.parse(response.body).should eql resp
		assigns["installation_state"].should be_eql "default"
		response.status.should eql(200)
	end

	it "should return state as update when mpk extension id is not null" do
		resp = ["extension_id" => 1, "installed_extension_id" => 1]
		stub_request(:any, "#{MarketplaceConfig::DATA_PIPE_URL}/dp-router").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		stub_request(:get, "#{MarketplaceConfig::ACC_API_URL}/product/#{MarketplaceConfig::TENANT_ID}/account/#{@account.id}/extensions.json?type=1%2C6").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		request.env["HTTP_MKP_EXTNID"] = "1"
		request.env["HTTP_MKP_VERSIONID"] = "1"
		request.env["HTTP_MKP_ROUTE"] = true
		post :router, params: { data_pipe: { token: "1234"}}, format: :json
		JSON.parse(response.body).should eql resp
		assigns["installation_state"].should be_eql "update"
		response.status.should eql(200)
	end

	it "state should be install when installed extension id is blank" do
		resp = ["extension_id" => 1]
		stub_request(:any, "#{MarketplaceConfig::DATA_PIPE_URL}/dp-router").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		stub_request(:get, "#{MarketplaceConfig::ACC_API_URL}/product/#{MarketplaceConfig::TENANT_ID}/account/#{@account.id}/extensions.json?type=1%2C6").to_return(body: resp.to_json, headers: {content_type: "application/json"}, status: 200)
		request.env["HTTP_MKP_EXTNID"] = "1"
		request.env["HTTP_MKP_VERSIONID"] = "1"
		request.env["HTTP_MKP_ROUTE"] = true
		post :router, params: { data_pipe: { token: "1234"}}, format: :json
		JSON.parse(response.body).should eql resp
		assigns["installation_state"].should be_eql "install"
		response.status.should eql(200)
	end
end
