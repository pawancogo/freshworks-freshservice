require_relative '../../spec_helper'
module Ams
  RSpec.describe AlertNotesController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    include(AlertNotesHelper)
    before do
      setup
      common_setup
    end
    def common_setup
      @alert_notes = alert_notes_data
    end
    it("create") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_notes))
      alert_note_id = parse_alert_notes(@alert_notes)["id"]
      create_params = parse_alert_notes(@alert_notes).except("id", "updated_at")
      post(:create, construct_params(create_params))
      assert_response(200)
      expect((JSON.parse(response.body)['alert_notes']['id'] == alert_note_id)).to(be_truthy)
    end
    it("destroy") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return([]))
      alert_note_id = parse_alert_notes(@alert_notes)["id"]
      delete(:destroy, construct_params(id: alert_note_id, alert_id: parse_alert_notes(@alert_notes)['alert_id']))
      assert_response(204)
    end
    it("update") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_notes))
      alert_note_id = parse_alert_notes(@alert_notes)["id"]
      post(:update, construct_params(update_alert_note_data(alert_note_id).merge(alert_id: parse_alert_notes(@alert_notes)['alert_id'])))
      assert_response(200)
      expect((JSON.parse(response.body)['alert_notes']['id'] == alert_note_id)).to(be_truthy)
    end
    it("add and resolve alert") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_notes))
      create_params = parse_alert_notes(@alert_notes).except("id", "updated_at")
      create_params["resolve_alert"] = 1
      post(:create, construct_params(create_params))
      assert_response(200)
    end
  end
end
