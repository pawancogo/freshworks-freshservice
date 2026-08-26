require_relative '../../spec_helper'
module Ams
  RSpec.describe SourcesController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    include(SourcesHelper)
    before do
      setup
      @source = sources_data
    end

    it("show") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@source))
      source_id = parse_source(@source)["id"]
      get(:show, controller_params(:id => source_id))
      assert_response(200)
      expect((JSON.parse(response.body)["sources"].count > 0)).to(be_truthy)
      expect((JSON.parse(response.body)["sources"].first["id"] == source_id)).to(be_truthy)
    end
    it("index") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@source))
      get(:index, controller_params)
      assert_response(200)
      expect((JSON.parse(response.body)["sources"].count > 0)).to(be_truthy)
    end

  end
end
