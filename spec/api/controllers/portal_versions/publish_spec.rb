# frozen_string_literal: true
require 'spec_helper'
RSpec.describe PortalVersionsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include PortalVersionsHelpers
  def publish_params
    { description: "Default Version - Use this version to Reset to Default", title: "Default" }
  end
  before do
    setup
    stub_private_api
  end
  def request_params
    { version: "_", format: :json }
  end
  it "publish when no draft is present" do
    test_role = @account.roles.find_by(name: 'Account Admin')
    ws_info = {
      role: test_role.id,
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
      ]
    }
    admin = add_test_esm_agent(@account, ws_info)
    login_as(admin)
    stub_portal_designer_feature_rspec
    allow_any_instance_of(Portal::Version).to receive(:draft).and_return(nil)
    post(:publish, construct_params(publish_params))
    assert_response(:not_found, response.body)
  end
  it "publish when draft is present" do
    test_role = @account.roles.find_by(name: 'Account Admin')
    ws_info = {
      role: test_role.id,
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
      ]
    }
    admin = add_test_esm_agent(@account, ws_info)
    login_as(admin)
    stub_portal_designer_feature_rspec
    create_draft(admin)
    post(:publish, construct_params(publish_params))
    assert_response(:ok, response.body)
    expect(JSON.parse(response.body)["portal_version"].keys).to(eq(api_expected_keys))
    expect(JSON.parse(response.body).dig("portal_version", "title")).to(eq("Default"))
    discard_draft(admin)
  end

end
