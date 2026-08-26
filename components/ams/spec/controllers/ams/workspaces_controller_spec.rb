require_relative '../../spec_helper'
module Ams
  RSpec.describe WorkspacesController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    include(WorkspacesHelper)
    before do
      setup
      @account = @account.make_current
      @account.clear_account_additional_settings_from_cache
      @account.features.alert_management.destroy
      Config.destroy_alert_management!
      @account.features.display_alert_management.create
    end
    it("create with esm") do
      begin
        (response_data = workspace_data(@account.workspaces.primary_workspace.display_id)
        allow_any_instance_of(ProxyService).to(receive(:perform).and_return(response_data))
        post(:create, controller_params)
        assert_response(200)
        ams_config = Config.alert_management(@account.workspaces.primary_workspace)
        expect(ams_config).to_not(be_nil)
        expect(JSON.parse(response_data.body)["account"]["id"]).to(eq(ams_config.config[:ams_account_id])))
      end
    end
  end
end
