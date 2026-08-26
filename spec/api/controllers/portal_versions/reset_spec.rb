# frozen_string_literal: true
require 'spec_helper'
RSpec.describe PortalVersionsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include PortalVersionsHelpers
  before do
    setup
    stub_private_api
  end
  def request_params
    { version: "_", format: :json }
  end
  it "reset to last published" do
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
    create_draft_with_dummy_params(admin)
    put(:reset, construct_params(to: "last_published", portal_id: @account.main_portal.id))
    assert_response(:no_content, response.body)
    discard_draft(admin)
  end
  it "reset to default" do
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
    put(:reset, construct_params(to: "default", portal_id: @account.main_portal.id))
    assert_response(:no_content, response.body)
  end
  it "reset invalid option" do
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
    put(:reset, construct_params(to: "invalid", portal_id: @account.main_portal.id))
    assert_response(:unprocessable_entity, response.body)
  end

end
