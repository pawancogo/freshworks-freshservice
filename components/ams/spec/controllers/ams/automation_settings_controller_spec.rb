require_relative '../../spec_helper'
module Ams
  RSpec.describe AutomationSettingsController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    before {setup}
    it("index") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(automation_settings))
      get(:index, controller_params)
      assert_response(200)
      expect(true).to(eq(JSON.parse(response.body)["incident_reopen"]))
      expect(true).to(eq(JSON.parse(response.body)["escalate_priority"]))
    end
    it("toggle") do
      resp = automation_settings
      parsed_body = JSON.parse(resp.body)
      parsed_body['incident_reopen'] = false
      resp.body = parsed_body.to_json
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(resp))
      put(:toggle, controller_params)
      assert_response(200)
      expect(false).to(eq(JSON.parse(response.body)["incident_reopen"]))
      expect(true).to(eq(JSON.parse(response.body)["escalate_priority"]))
    end
    def automation_settings
      automation_settings = OpenStruct.new
      automation_settings.body = {
        incident_reopen: true,
        escalate_priority: true
      }.to_json
      automation_settings
    end
  end
end
