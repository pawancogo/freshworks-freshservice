require_relative '../../spec_helper'

module Ams
  RSpec.describe AccountsController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    before { setup }
    include AccountsHelper

    before(:each) do
      @account.features.alert_management.destroy
      Config.destroy_alert_management!
      @account.features.display_alert_management.create
    end

    it("create") do
      response_data = account_data
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(response_data))
      post(:create, controller_params)
      assert_response(200)
      ams_config = Config.alert_management(Workspace.current)
      expect(ams_config).to_not(be_nil)
      expect(JSON.parse(response_data.body)["id"]).to(eq(ams_config.config[:ams_account_id]))
    end
    it("create without display alert management") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(account_data))
      @account.features.display_alert_management.destroy
      post(:create, controller_params)
      assert_response(403)
      expect(Config.alert_management(Workspace.current)).to(be_nil)
    end
    it("create when display alert management not present") do
      @account.features.alert_management.create
      @account.features.display_alert_management.destroy
      post(:create, controller_params)
      assert_response(403)
      assert_includes(response.body, "Please upgrade your account")
    end
  end
end
