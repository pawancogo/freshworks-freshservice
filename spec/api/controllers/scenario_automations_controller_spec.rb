require 'spec_helper'
require_relative("../../../spec/spec_helper")
RSpec.describe ScenarioAutomationsController, type: :controller, v2_controller: true do
  include ::AutomationsHelper
  include ::Helpdesk::AccessibleElements
  include ::ScenarioAutomationsTestHelper

  before do
    setup
  end

  it "list all scenarios esm" do
    begin
      (
      get(:index, controller_params(:version => "private"))
      assert_response(200)
      response_hash = parse_response(response.body).deep_symbolize_keys
      expect(true).to(eq(response_hash[:scenario_automations].present?)))
    ensure

    end
  end
  it "list all scenarios esm without ws" do
    begin
      (allow_any_instance_of(User).to(receive(:user_workspaces_exclude_global).and_return([]))
      allow(WorkspaceBlueprint).to(receive(:render_as_hash).and_return({}))
      get(:index, controller_params(:version => "private", :workspace_id => Workspace.primary_workspace.display_id))
      assert_response(400))
    ensure

    end
  end
  it "list all scenarios esm without ws2" do
    begin
      (
      allow_any_instance_of(User).to(receive(:user_workspaces_exclude_global).and_return([]))
      allow(WorkspaceBlueprint).to(receive(:render_as_hash).and_return({}))
      get(:index, controller_params(:version => "private"))
      assert_response(200))
    ensure

    end
  end
  it "list all scenarios esm workspace param" do
    begin
      (
      @agent.make_current
      accessible_scenarios(Workspace.primary_workspace.display_id)
      User.reset_current)
    ensure

    end
  end
  it "should list scenarios accessible only to the user" do
    scn_automation = create_scn_automation_rule(get_scenario_automation_params(:agent_id => @agent.id))
    get(:index, controller_params(:version => "private"))
    assert_response(200)
    response_hash = parse_response(response.body).deep_symbolize_keys
    expect(response_hash).to(eq(scenario_list_pattern(accessible_scenarios(Workspace.primary_workspace.display_id))))
    expect(response_hash[:scenario_automations].select do |entity|
      entity[:id].eql?(scn_automation.id)
    end.present?).to(eq(true))
  end
  it "should list scenarios accessible only to the user based on role" do
    role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets", "0", "merge_or_split_ticket"]), :modules_scope => ({ :tickets_scope => "2" }))
    temp_agent = add_agent(@account, :active => 1, :role_ids => ([role.id]))
    scn_automation = create_scn_automation_rule(get_scenario_automation_params(:agent_id => temp_agent.id))
    get(:index, controller_params(:version => "private"))
    assert_response(200)
    response_hash = parse_response(response.body).deep_symbolize_keys
    expect(response_hash).to(eq(scenario_list_pattern(accessible_scenarios(Workspace.primary_workspace.display_id))))
    expect(response_hash[:scenario_automations].select do |entity|
      entity[:id].eql?(scn_automation.id)
    end.blank?).to(eq(true))
  end
end
