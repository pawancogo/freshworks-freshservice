# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/HttpPositionalArguments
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
  it "destroy when no draft is present" do
    stub_portal_designer_feature_rspec
    allow_any_instance_of(Portal::Version).to receive(:draft).and_return(nil)
    test_role = @account.roles.find_by(name: 'Account Admin')
    ws_info = {
      role: test_role.id,
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
      ]
    }
    user = add_test_esm_agent(@account, ws_info)
    login_as(user)
    delete(:destroy, construct_params(id: :draft, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
    assert_response(:no_content)
  end
  it "destroy when draft is present" do
    test_role = @account.roles.find_by(name: 'Account Admin')
    ws_info = {
      role: test_role.id,
      workspace_info: [
        { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
      ]
    }
    user = add_test_esm_agent(@account, ws_info)
    login_as(user)
    stub_portal_designer_feature_rspec
    create_draft(user)
    expect(current_draft).to_not(be_nil)
    login_as(user)
    delete(:destroy, construct_params(id: :draft, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
    assert_response(:no_content)
    expect(current_draft).to(be_nil)
  end
  it "destroy when id passed is current version" do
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
    version = create_new_version(admin)
    version.publish!
    delete(:destroy, construct_params(id: version.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
    assert_response(:unprocessable_entity)
    expect("message" => "Cannot Destroy Current Version").to(eq(JSON.parse(response.body)))
  end
  it "destroy when id passed is not current version" do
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
    version = create_new_version(admin)
    delete(:destroy, construct_params(id: version.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
    assert_response(:no_content)
  end

end
