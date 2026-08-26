
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
require(Rails.root.join('components/itil/spec/helpers/itil/pcr_advanced_export_helper.rb'))
require_relative '../../spec_helper'

RSpec.describe Change::ChangesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include(Itil::ChangeHelper)
  include(JsonPattern)
  include(Itil::AdminHelper)
  include(SearchStubHelper)
  include(WorkspacesHelper)
  include(Itil::WorkspaceHelper)
  include ::Itil::PcrAdvancedExportHelper

  before do
    setup
    Sidekiq::Worker.clear_all
  end
  def single_workspace_setup
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
  end
  it("private api search with workspace") do
    begin
      (
      subject = (Faker::Lorem.word + Time.zone.now.to_s)
      change = create_change(:subject => subject, :workspace_id => workspace_display_id)
      stub_search_service_request([change.id], "change")
      get(:itil_search, controller_params(:type => "CHANGE", :q => subject))
      assert_response(200)
      expect(workspace_display_id).to(eq(JSON.parse(response.body)["changes"].first["workspace_id"])))
    ensure
      (
      change&.destroy)
    end
  end
  it("private api search with workspace single mode") do
    begin
      (single_workspace_setup
      subject = (Faker::Lorem.word + Time.zone.now.to_s)
      change = create_change(:subject => subject, :workspace_id => workspace_display_id)
      stub_search_service_request([change.id], "change")
      get(:itil_search, controller_params(:type => "CHANGE", :q => subject))
      assert_response(200)
      expect(JSON.parse(response.body)["changes"].first.key?("workspace_id")).to(eq(true)))
    ensure

      change&.destroy
    end
  end
  it("private index change with workspace") do
    begin
      (stub_private_api
      get(:index, controller_params(:type => "CHANGE"))
      changes = JSON.parse(response.body)["changes"]
      assert_response(200)
      changes.each { |change| expect(change.key?("workspace_id")).to(eq(true)) })
    ensure
      (
      stub_public_api)
    end
  end
  it("private index change with workspace single mode") do
    begin
      (stub_private_api
      single_workspace_setup
      get(:index, controller_params(:type => "CHANGE"))
      changes = JSON.parse(response.body)["changes"]
      assert_response(200)
      changes.each { |change| expect(change.key?("workspace_id")).to(eq(true)) })
    ensure

      stub_public_api
    end
  end
  it("public index change should not have workspace") do
    begin
      stub_public_api
      stub_search_response('change')
      get(:index, controller_params(:type => "CHANGE"))
      changes = JSON.parse(response.body)["changes"]
      assert_response(200)
      changes.each do |change|
        expect(change.key?('workspace_id')).to(eq(true))
      end
    end
  end
  it("private show with workspace") do
    begin
      (stub_private_api
      add_agent_to_workspace(@agent, :privilege_list => privilege_list("change", "get"), :workspace_display_id => workspace_display_id)
      change = create_change(:workspace_id => workspace_display_id, :owner_id => @agent.id)
      get(:show, controller_params(:type => "CHANGE", :id => change.display_id))
      assert_response(200)
      response_change = JSON.parse(response.body)["change"]
      expect(workspace_display_id).to(eq(response_change["workspace_id"])))
    ensure
      (
      change&.destroy
      stub_public_api)
    end
  end
  it("private show with workspace single mode") do
    begin
      (stub_private_api
      single_workspace_setup
      add_agent_to_workspace(@agent, :privilege_list => privilege_list("change", "get"), :workspace_display_id => workspace_display_id)
      change = create_change(:workspace_id => workspace_display_id, :owner_id => @agent.id)
      get(:show, controller_params(:type => "CHANGE", :id => change.display_id))
      assert_response(200)
      expect(JSON.parse(response.body)["change"].key?("workspace_id")).to(eq(true)))
    ensure
      change&.destroy
      stub_public_api
    end
  end
  it("public show should not have workspace") do
    begin
      stub_public_api
      add_agent_to_workspace(@agent, :privilege_list => privilege_list("change", "get"), :workspace_display_id => workspace_display_id)
      change = create_change(:workspace_id => workspace_display_id, :owner_id => @agent.id)
      get(:show, controller_params(:type => "CHANGE", :id => change.display_id))
      assert_response(200)
      response_change = JSON.parse(response.body)["change"]
      expect(response_change.key?('workspace_id')).to(eq(true))
    ensure
      (
      change&.destroy)
    end
  end
end
