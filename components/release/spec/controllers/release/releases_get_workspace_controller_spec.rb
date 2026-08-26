require_relative '../../spec_helper'
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
module Release
  RSpec.describe ReleasesController, type: :controller, v2_controller: true do
    routes { Release::Engine.routes }
    include(::Itil::ReleaseHelper)
    include(::Itil::AdminHelper)
    include(::WorkspacesHelper)
    include(::Itil::WorkspaceHelper)
    before do
      setup
      Sidekiq::Worker.clear_all
    end
    def single_workspace_setup
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)

    end
    it("private index release with workspace") do
      begin
        (stub_private_api

        get(:index, controller_params(:type => "RELEASE"))
        releases = JSON.parse(response.body)["releases"]
        assert_response(200)
        releases.each { |release| expect(release.key?("workspace_id")).to(eq(true)) })
      ensure
        (
        stub_public_api)
      end
    end
    it("private index release with workspace single mode") do
      begin
        (stub_private_api
        single_workspace_setup
        get(:index, controller_params(:type => "RELEASE"))
        releases = JSON.parse(response.body)["releases"]
        assert_response(200)
        releases.each { |release| expect(release.key?("workspace_id")).to(eq(true)) })
      ensure
        stub_public_api
      end
    end
    it("public index release should not have workspace") do
      begin
        (stub_private_api
        get(:index, controller_params(:type => "RELEASE"))
        releases = JSON.parse(response.body)["releases"]
        assert_response(200)
        releases.each do |release|
          expect(release.key?('workspace_id')).to(eq(true))
        end)
      ensure

      end
    end
    it("private show with workspace") do
      begin
        (stub_private_api

        add_agent_to_workspace(@agent, :privilege_list => privilege_list("release", "get"), :workspace_display_id => workspace_display_id)
        release = create_release(:workspace_id => workspace_display_id, :owner_id => @agent.id)
        get(:show, controller_params(:type => "RELEASE", :id => release.display_id))
        assert_response(200)
        response_release = JSON.parse(response.body)["release"]
        expect(workspace_display_id).to(eq(response_release["workspace_id"])))
      ensure
        (
        release&.destroy
        stub_public_api)
      end
    end
    it("private show with workspace single mode") do
      begin
        (stub_private_api
        single_workspace_setup
        add_agent_to_workspace(@agent, :privilege_list => privilege_list("release", "get"), :workspace_display_id => workspace_display_id)
        release = create_release(:workspace_id => workspace_display_id, :owner_id => @agent.id)
        get(:show, controller_params(:type => "RELEASE", :id => release.display_id))
        assert_response(200)
        expect(JSON.parse(response.body)["release"].key?("workspace_id")).to(eq(true)))
      ensure
        release&.destroy
        stub_public_api
      end
    end
    it("public show should not have workspace") do
      begin
        stub_public_api

        add_agent_to_workspace(@agent, :privilege_list => privilege_list("release", "get"), :workspace_display_id => workspace_display_id)
        release = create_release(:workspace_id => workspace_display_id, :owner_id => @agent.id)
        get(:show, controller_params(:type => "RELEASE", :id => release.display_id))
        assert_response(200)
        response_release = JSON.parse(response.body)["release"]
        expect(response_release.key?('workspace_id')).to(eq(true))
      ensure
        (
        release&.destroy)
      end
    end
  end
end
