require_relative '../../spec_helper'

module Ams
   RSpec.describe AlertIntelligenceController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    include(AlertIntelligenceHelper)

    before(:each) do
      setup
      @account.features.alert_management.destroy
      Config.destroy_alert_management!
      @account.features.alert_management.create
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(::Account).to receive(:freddy_insights_feature?).and_return(true)
      @account.features.display_alert_intelligence.create
      @alert_intelligence = alert_intelligence_data
    end

    it("index") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_intelligence))
      get(:index, params: controller_params[:params])
      assert_response(200)
      expect((JSON.parse(response.body)["alert_intelligence"] == parse_data(@alert_intelligence))).to(be_truthy)
    end
    it("index without alert management") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_intelligence))
      @account.features.alert_management.destroy
      get(:index, params: controller_params[:params])
      expect(Config.alert_management(Workspace.current)).to(be_nil)
      assert_response(403)
    end
    it("index without display alert intelligence") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_intelligence))
      @account.features.display_alert_intelligence.destroy
      get(:index, params: controller_params[:params])
      assert_response(403)
    end
    it("toggle on") do
      struct = alert_intelligence_data(:enabled => true)
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(struct))
      post(:toggle, construct_params(:enable => true))
      assert_response(200)
      expect((JSON.parse(response.body).dig("alert_intelligence", "enabled") == true)).to(be_truthy)
    end
    it("toggle off") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(alert_intelligence_data))
      post(:toggle, construct_params(:enable => false))
      assert_response(200)
      expect((JSON.parse(response.body).dig("alert_intelligence", "enabled") == false)).to(be_truthy)
    end
    it("insights") do
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(freddy_insights_data))
      get(:insights, params: controller_params[:params])
      assert_response(200)
      expect(JSON.parse(response.body)["alert_grouping_metric"].present?).to(eq(true))
    end
  end
end
