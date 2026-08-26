require_relative '../../spec_helper'
module Ams
  RSpec.describe IntegrationAssetMappingsController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    include(IntegrationsHelper)
    include(FreshreleaseHelper)
    def wrap_cname(params)
      { :integration_asset_mapping => params }
    end
    before do
      setup
      common_setup
    end
    let(:auth_header) do
      generate_fr_jwt
    end
    def common_setup
      @integration = integrations_data
      allow_any_instance_of(ProxyService).to receive(:perform).and_return(integration_asset_mappings)
    end
    it("get asset mappings") do
      integration_id = parse_integration(@integration)["id"]
      get(:index, controller_params(:integration_id => integration_id, :version => "private"))
      assert_response(200)
      parsed_response = JSON.parse(response.body)
      expect(2).to(eq(parsed_response["assets"].count))
    end
    it('get asset mappings in global workspace context') do
      @agent.make_current
      Current.private_api = true
      request.headers['Authorization'] = "Token #{auth_header}"
      request.headers['run-as-user'] = @agent.email
      request.env['HTTP_ACCEPT'] = 'application/json'
      BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow(Workspace).to(receive(:current).and_return(@account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)))
      integration_id = parse_integration(@integration)['id']
      expect(ProxyService).to receive(:new) do |params, url, method|
        expect(params).to be_an(ActionController::Parameters)
        expect(params.to_h).to eq({
          'version' => 'private',
          'format' => 'json',
          'integration_id' => integration_id.to_s,
          'controller' => 'ams/integration_asset_mappings',
          'action' => 'index'
        })
        expect(url).to eq("/api/_/ams/integrations/#{integration_id.to_s}/asset-mappings")
        expect(method).to eq(:GET)
      end.and_call_original
      get(:index, controller_params(integration_id: integration_id, version: 'private'))
      assert_response(200)
      parsed_response = JSON.parse(response.body)
      expect(2).to(eq(parsed_response['assets'].count))
    end
  end
end
