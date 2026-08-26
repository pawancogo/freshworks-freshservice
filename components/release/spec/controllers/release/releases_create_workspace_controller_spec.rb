require_relative '../../spec_helper'
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_form_fields_helper.rb'))
module Release
  RSpec.describe ReleasesController, type: :controller, v2_controller: true do
    routes { Release::Engine.routes }
    include(::Itil::ReleaseHelper)
    include(::Itil::AdminHelper)
    include(::AttachmentHelper)
    include(::Ticket::TicketsTestHelper)
    include(::WorkspacesHelper)
    include(::Itil::WorkspaceHelper)
    include(::Itil::WorkspaceFormFieldsHelper)
    include(::Release::WorkspaceHelper)
    include(::Release::WorkspaceCreateAssertHelper)
    before do
      setup
      Sidekiq::Worker.clear_all
    end
    it("public release create with workspace") do
      begin
        stub_public_api
        workspace_setup("release")
        post(:create, construct_params({ :type => "RELEASE" }, release_params(:workspace_display_id => primary_workspace.display_id)))
        assert_response(201)
        expect(parse_response(@response.body)['release'].key?('workspace_id')).to(eq(true))
      ensure

      end
    end
    it("private release create with invalid workspace id") do
      begin
        (stub_private_api
        workspace_setup("release", false)
        post(:create, construct_params({ :type => "RELEASE" }, release_params(:workspace_display_id => Faker::Number.number(digits: 21))))
        assert_response(403))
      ensure
        (stub_public_api
        )
      end
    end
    it("private release create with invalid workspace id type") do
      begin
        (stub_private_api
        workspace_setup("release", false)
        post(:create, construct_params({ :type => "RELEASE" }, release_params(:workspace_display_id => Faker::Lorem.word)))
        assert_response(403))
      ensure
        (stub_public_api
        )
      end
    end
    it("private release create without workspace id") do
      begin
        (stub_private_api
        workspace_setup("release", false)
        params = release_params.except(:workspace_id)
        post(:create, construct_params({ :type => "RELEASE" }, params))
        assert_response(201)
        expect(primary_workspace.display_id).to(eq(parse_response(@response.body)["release"]["workspace_id"])))
      ensure
        (stub_public_api
        )
      end
    end
    it("private release create in workspace user do not have permission") do
      begin
        (stub_private_api
        workspace_setup("release", false)
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        post(:create, construct_params({ :type => "RELEASE" }, release_params(:workspace_display_id => new_workspace.display_id)))
        assert_response(403))
      ensure
        (stub_public_api
        )
      end
    end
    it("private release create with assets with workspace") do
      begin
        (stub_private_api
        workspace_setup("release", true, ["view_ci"])
        config_item = config_item_create(:workspace_display_id => primary_workspace.display_id)
        post(:create, construct_params({ :type => "RELEASE" }, release_params.merge(:assets => ([{ :display_id => config_item.display_id }]))))
        assert_response(201)
        release = @account.releases.find_by(:display_id => parse_response(@response.body)["release"]["id"])
        expect(release.config_items.include?(config_item)).to(eq(true)))
      ensure
        (stub_public_api

        release&.destroy
        config_item&.destroy)
      end
    end
    it("private release create with default fields with workspace") do
      begin
        (stub_private_api
        workspace_setup("release")
        post(:create, construct_params({ :type => "RELEASE" }, release_params(:workspace_display_id => primary_workspace.display_id)))
        assert_response(201)
        expect(primary_workspace.display_id).to(eq(parse_response(@response.body)["release"]["workspace_id"])))
      ensure
        (stub_public_api
        )
      end
    end
  end
end
