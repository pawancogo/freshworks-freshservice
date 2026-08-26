# frozen_string_literal: true
require 'spec_helper'
RSpec.describe PortalVersionsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include PortalVersionsHelpers
  def draft_params(overriden_params = {})
    { content: Portal::Version.default_version(@account.main_portal).content }.deep_merge(overriden_params)
  end
  before do
    setup
    stub_private_api
  end
  def request_params
    { version: "_", format: :json }
  end
  it "draft create new" do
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
    discard_draft(admin)
    post(:draft, construct_params(draft_params))
    expect(JSON.parse(response.body)["portal_version"].keys).to(eq(api_expected_keys))
    assert_response(:ok, response.body)


  end
  it "draft update existing" do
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
    post(:draft, construct_params(draft_params(content: ({ pages: ({ portal_home: "This is no home" }) }))))
    assert_response(:ok, response.body)
    expect(JSON.parse(response.body)["portal_version"].keys).to(eq(api_expected_keys))
    expect(JSON.parse(response.body).dig("portal_version", "content", "pages", "portal_home")).to(eq("This is no home"))
    discard_draft(admin)
    
  end
  it "draft when css is invalid" do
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
    post(:draft, params: construct_params(draft_params(content: ({ template: ({ custom_css: 'invalidcss' }) })))[:params])
    assert_response(:unprocessable_entity, response.body)
    expect(JSON.parse(response.body)).to(eq("message" => "Invalid CSS after \"invalidcss\": expected \"{\", was \"\""))
  end

end
