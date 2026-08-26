require_relative '../../spec_helper'
module Ams
  RSpec.describe AlertRulesController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }
    include(AlertRulesHelper)
    include(GroupsTestHelper)
    include(DepartmentsTestHelper)
    before { setup }
    it("create") do
      @alert_rule = alert_rules_data_without_action
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_rule))
      rule_id = parse_rule(@alert_rule)["id"]
      create_params = parse_rule(@alert_rule).except("id")
      post(:create, construct_params(create_params))
      assert_response(200)
      expect(rule_id).to(eq(JSON.parse(response.body)["alert_rules"].first["id"]))
    end
    ["group_id", "department_id", "status", "impact", "urgency", "priority"].each do |field|
      define_method("test_create_with_invalid_#{field}") do
        @alert_rule = alert_rules_data
        allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_rule))
        create_params = parse_rule(@alert_rule).except("id")
        create_params["actions"][field] = 0
        post(:create, construct_params(create_params))
        assert_response(422)
        response_body = JSON.parse(response.body)
        expect("invalid_value").to(eq(response_body["errors"][0]["code"]))
        expect(field).to(eq(response_body["errors"][0]["field"]))
      end
    end
    it("update") do
      @alert_rule = alert_rules_data
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_rule))
      rule_id = parse_rule(@alert_rule)["id"]
      group = create_group(Account.current)
      params = update_data(rule_id)
      params['actions']['group_id'] = group.id
      post(:update, construct_params(params))
      assert_response(200)
      expect(rule_id).to(eq(JSON.parse(response.body)["alert_rules"].first["id"]))
    end
    it("index") do
      @alert_rule = alert_rules_data
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(@alert_rule))
      get(:index, controller_params)
      assert_response(200)
      expect((JSON.parse(response.body)["alert_rules"].count > 0)).to(be_truthy)
    end
    it("show") do
      alert_rule = alert_rule_payload
      rule_id = alert_rule["alert_rule"]["id"]
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(construct_alert_rule_response(alert_rule)))
      get(:show, controller_params(:id => rule_id))
      assert_response(200)
      expect(rule_id).to(eq(JSON.parse(response.body)["alert_rule"]["id"]))
    end
    it("show with transformed department id") do
      alert_rule = alert_rule_payload
      dept = create_itil_department
      alert_rule["alert_rule"]["actions"]["mark_as_resolved"] = false
      alert_rule["alert_rule"]["actions"]["department_id"] = dept.id
      rule_id = alert_rule["alert_rule"]["id"]
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(construct_alert_rule_response(alert_rule)))
      get(:show, controller_params(:id => rule_id))
      assert_response(200)
      alert_rule_response = JSON.parse(response.body)["alert_rule"]
      expect(dept.id).to(eq(alert_rule_response["actions"]["department"]["id"]))
      expect(dept.name).to(eq(alert_rule_response["actions"]["department"]["value"]))
    end
    it("show with transformed group id") do
      alert_rule = alert_rule_payload
      group = create_group(Account.current)
      alert_rule["alert_rule"]["actions"]["mark_as_resolved"] = false
      alert_rule["alert_rule"]["actions"]["group_id"] = group.id
      rule_id = alert_rule["alert_rule"]["id"]
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(construct_alert_rule_response(alert_rule)))
      get(:show, controller_params(:id => rule_id))
      assert_response(200)
      alert_rule_response = JSON.parse(response.body)["alert_rule"]
      expect(rule_id).to(eq(alert_rule_response["id"]))
      expect(group.id).to(eq(alert_rule_response["actions"]["group"]["id"]))
      expect(group.name).to(eq(alert_rule_response["actions"]["group"]["value"]))
    end
    it("destroy") do
      @alert_rule = alert_rules_data
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(true))
      rule_id = parse_rule(@alert_rule)["id"]
      delete(:destroy, construct_params(:id => rule_id))
      assert_response(204)
    end
    it("reorder") do
      @alert_rule = alert_rules_data
      rule_id = parse_rule(@alert_rule)["id"]
      allow_any_instance_of(ProxyService).to(receive(:perform).and_return(true))
      put(:reorder, construct_params(reorder_data(rule_id)))
      assert_response(204)
    end
  end
end
