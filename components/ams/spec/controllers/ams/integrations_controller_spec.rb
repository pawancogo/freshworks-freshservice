require_relative '../../spec_helper'
module Ams
  RSpec.describe IntegrationsController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    include(IntegrationsHelper)
    def wrap_cname(params)
      { :integration => params }
    end
    before do
      setup
      common_setup
    end
    def common_setup
      @integration = integrations_data
      @integration_with_hash = integration_data_with_hash
      allow_any_instance_of(ProxyService).to receive(:perform).and_return(@integration)
    end
    it("create with hash") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@integration_with_hash))
      integration_id = parse_integration(@integration_with_hash)["id"]
      # Omit top-level workspace_id from params — random fixture display_id can trigger 403 in workspace auth.
      create_params = parse_integration(@integration_with_hash).except("id", "alert_profile_id", "workspace_id")
      post(:create, construct_params(create_params))
      assert_response(200)
      expect(integration_id).to(eq(JSON.parse(response.body)["integration"]["id"]))
    end
    it("update") do
      integration_id = parse_integration(@integration)["id"]
      params = construct_params(update_data(integration_id)).deep_stringify_keys
      allow_any_instance_of(ProxyService).to receive(:initialize).with(params['params'].except('version', 'format', 'id'), "/api/_/ams/integrations/#{integration_id}", :PUT, accessible_workspace_ids: Array(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
      post(:update, :params => params["params"])
      assert_response(200)
      expect(integration_id).to(eq(JSON.parse(response.body)["integrations"].first["id"]))
    end
    it("update with hash") do
      integration_id = parse_integration(@integration_with_hash)["id"]
      params = construct_params(update_data(integration_id)).deep_stringify_keys
      allow_any_instance_of(ProxyService).to receive(:initialize).with(params['params'].except('version', 'format', 'id'), "/api/_/ams/integrations/#{integration_id}", :PUT, accessible_workspace_ids: Array(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@integration_with_hash))
      post(:update, :params => params["params"])
      assert_response(200)
      expect(integration_id).to(eq(JSON.parse(response.body)["integration"]["id"]))
    end
    it("index") do
      allow_any_instance_of(ProxyService).to receive(:initialize).with({ 'version' => 'v2', 'format' => 'json', 'controller' => 'ams/integrations', 'action' => 'index' }, '/api/_/ams/integrations', :GET)
      get(:index, controller_params)
      assert_response(200)
      expect((JSON.parse(response.body)["integrations"].count > 0)).to(be_truthy)
    end
    it("index with filter") do
      allow_any_instance_of(ProxyService).to receive(:initialize).with({ 'filter' => ([{ 'condition' => 'asset_id', 'operator' => 'is_in', 'value' => '224' }]), 'version' => 'v2', 'format' => 'json', 'controller' => 'ams/integrations', 'action' => 'index' }, '/api/_/ams/integrations', :GET)
      get(:index, controller_params(filter: ([{ condition: 'asset_id', operator: 'is_in', value: '224' }])))
      assert_response(200)
      expect((JSON.parse(response.body)["integrations"].count > 0)).to(be_truthy)
    end
    it("index with ids") do
      allow_any_instance_of(ProxyService).to receive(:initialize).with({ 'version' => 'v2', 'format' => 'json', 'controller' => 'ams/integrations', 'action' => 'index', 'ids' => '1,2' }, '/api/_/ams/integrations', :GET)
      get(:index, controller_params(:ids => [1, 2].join(",")))
      assert_response(200)
      expect((JSON.parse(response.body)["integrations"].count > 0)).to(be_truthy)
    end
    it('search') do
      allow_any_instance_of(ProxyService).to receive(:initialize).with({ 'version' => 'v2', 'format' => 'json', 'controller' => 'ams/integrations', 'action' => 'search' }, '/api/_/ams/channel/integrations', :GET)
      get(:search, controller_params)
      assert_response(200)
      expect((JSON.parse(response.body)['integrations'].count > 0)).to(be_truthy)
    end
    it('search with filter') do
      allow_any_instance_of(ProxyService).to receive(:initialize).with({ 'filter' => ([{ 'condition' => 'asset_id', 'operator' => 'is_in', 'value' => '224' }]), 'version' => 'v2', 'format' => 'json', 'controller' => 'ams/integrations', 'action' => 'search' }, '/api/_/ams/channel/integrations', :GET)
      get(:search, controller_params(filter: ([{ condition: 'asset_id', operator: 'is_in', value: '224' }])))
      assert_response(200)
      expect((JSON.parse(response.body)['integrations'].count > 0)).to(be_truthy)
    end
    it('search with ids') do
      allow_any_instance_of(ProxyService).to receive(:initialize).with({ 'version' => 'v2', 'format' => 'json', 'controller' => 'ams/integrations', 'action' => 'search', 'ids' => '1,2' }, '/api/_/ams/channel/integrations', :GET)
      get(:search, controller_params(ids: [1, 2].join(',')))
      assert_response(200)
      expect((JSON.parse(response.body)['integrations'].count > 0)).to(be_truthy)
    end
    it("show") do
      @integration = integration_data
      integration_id = parse_integration(@integration)["id"]
      allow_any_instance_of(ProxyService).to receive(:initialize).with({ 'version' => 'v2', 'format' => 'json', 'id' => integration_id.to_s, 'controller' => 'ams/integrations', 'action' => 'show' }, "/api/_/ams/integrations/#{integration_id}", :GET)
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@integration))
      get(:show, controller_params(:id => integration_id))
      assert_response(200)
      assert_operator(JSON.parse(response.body)["integration"].count, :>, 0)
      expect(integration_id).to(eq(JSON.parse(response.body)["integration"]["id"]))
    end
    it("show with hash") do
      integration_id = parse_integration(@integration_with_hash)["id"]
      allow_any_instance_of(ProxyService).to receive(:initialize).with({ 'version' => 'v2', 'format' => 'json', 'id' => integration_id.to_s, 'controller' => 'ams/integrations', 'action' => 'show' }, "/api/_/ams/integrations/#{integration_id}", :GET)
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@integration_with_hash))
      get(:show, controller_params(:id => integration_id))
      assert_response(200)
      assert_operator(JSON.parse(response.body)["integration"].count, :>, 0)
      expect(integration_id).to(eq(JSON.parse(response.body)["integration"]["id"]))
    end
    it("destroy") do
      integration_id = parse_integration(@integration)["id"]
      params = construct_params(:id => integration_id)
      allow_any_instance_of(ProxyService).to receive(:initialize).with({}, "/api/_/ams/integrations/#{integration_id}", :DELETE, accessible_workspace_ids: Array(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return([]))
      delete(:destroy, params)
      assert_response(202)
    end
    it("autocomplete") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@integration))
      name = parse_integration(@integration)["name"]
      get(:autocomplete, controller_params(:q => name[0, (name.length - 2)]))
      assert_response(200)
      expect(name).to(eq(JSON.parse(response.body)["integrations"].first["name"]))
    end
    it("regex validate") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(regex_validate_data))
      data = parse_regex_validate(regex_validate_data)
      get(:regex_validate, controller_params(:regex => "(.*)"))
      assert_response(200)
      response_body = JSON.parse(response.body)
      expect(true).to(eq(response_body["valid"]))
      expect(data["capture_groups"]).to(eq(response_body["capture_groups"]))
      expect(data["named_groups"]).to(eq(response_body["named_groups"]))
    end
    it("regex validate when ams response is unauthorized") do
      allow_any_instance_of(RestClient::Exception).to(receive(:http_code).and_return(401))
      allow_any_instance_of(ProxyService).to receive(:perform).and_raise(RestClient::Exception)
      get(:regex_validate, controller_params(:regex => "(.*)"))
      assert_response(401)
      expect(ams_reponse_unauthorized["errors"]).to(eq(JSON.parse(response.body)["errors"]))
    end

  end
end
