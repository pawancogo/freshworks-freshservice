# frozen_string_literal: true
require 'spec_helper'

RSpec.describe RoleUpdate do
  include GroupHelper
  include RolesHelper
  include ContactFieldsHelper

  setup :activate_authlogic

  let(:test_role) { create_role(privilege_list: %w[manage_tickets view_contacts manage_solutions view_field_groups]) }

  before(:each) do
    stub_access_control
  end

  def create_user_field_group(visibility)
    admin_role1 = create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] })
    admin_role2 = create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] })
    view_access_role_ids = [admin_role1.id]
    edit_access_role_ids = [admin_role2.id]
    UserFieldGroup.create!(label: 'delete test', visibility: visibility, view_access_role_ids: view_access_role_ids, edit_access_role_ids: edit_access_role_ids)
  end

  it 'should update privileges of users' do
    User::SCOPE_MAPPING_BY_TOKEN.except('specified_groups').each do |_key, value|
      ws_info = {
        workspace_info: [
          { workspace_id: @account.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2, scope: value }] }
        ]
      }
      test_user = add_test_esm_agent(@account, ws_info)
      log_in(test_user)
      test_role.privilege_list = %w[manage_solutions view_releases view_solutions view_problems]
      test_role.save(validate: false)
      RoleUpdate.new.perform({ account_id: @account.id, role_id: test_role.id, privileges_changed: true, scopes_changed: false, current_user_id: @agent.id })
      expected_privilege = Hash[User::SCOPE_MAPPING_KEY_BY_TOKEN.values.map { |item| [item, '0'] }]
      expected_privilege[User::SCOPE_MAPPING_KEY_BY_TOKEN[value]] = test_role.privileges
      expect(test_user.reload.workspace_privileges.find_by(workspace_id: @account.global_workspace_from_cache.display_id).privileges_adv).to eq(expected_privilege)
      expect(test_user.agent.scopes).to eq(test_user.agent.acl_view_privilege_scopes)
    end
  end

  it 'should update privilege_scope with view edit field access' do
    field_group = create_user_field_group(UserFieldGroup::visibilities[:specific_admins])
    ws_info = {
      workspace_info: [
        { workspace_id: @account.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
      ]
    }
    test_user = add_test_esm_agent(@account, ws_info)
    log_in(test_user)
    role_params = { privilege_list: %w[manage_solutions view_releases view_solutions view_field_groups edit_field_groups] }
    RoleUpdateService.new({role_params: role_params, role_obj: test_role}).call
    dynamic_role = DynamicRolePermission.new({ resource_type: 'UserFieldGroup', resource_id: field_group.id, privilege: PRIVILEGES[:view_field_groups], role_id: test_role.id })
    dynamic_role.save
    dynamic_role = DynamicRolePermission.new({ resource_type: 'UserFieldGroup', resource_id: field_group.id, privilege: PRIVILEGES[:edit_field_groups], role_id: test_role.id })
    dynamic_role.save
    RoleUpdate.new.perform({account_id: @account.id, role_id: test_role.id, privileges_changed: true, scopes_changed: false, current_user_id: test_user.id })
    text_field = create_contact_field(cf_params({ field_type: 'custom_text', label: 'test field', user_field_group_id: field_group.id }))
    expect(test_user.reload.workspace_privileges.find_by(workspace_id: @account.global_workspace_from_cache.display_id).privilege_scope).not_to be_nil
    expect(test_user.viewable_contact_fields.map(&:id).include?(text_field.id)).to be(true)
    expect(test_user.editable_contact_fields.map(&:id).include?(text_field.id)).to be(true)
  ensure
    dynamic_role.destroy
    field_group.destroy
  end

  it 'should update privileges of users with specified groups' do
    test_group = create_group(@account, { workspace_id: Workspace.primary_workspace_display_id })
    ws_info = {
      workspace_info: [
        { workspace_id: @account.global_workspace_from_cache.display_id, observer_of: [], member_of: [test_group.id], roles: [{ role_id: test_role.id, role_type: 2, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: test_group.id }] }
      ]
    }
    test_user = add_test_esm_agent(@account, ws_info)
    log_in(test_user)
    test_role.privilege_list = %w[manage_solutions view_releases]
    test_role.save(validate: false)
    RoleUpdate.new.perform({ account_id: @account.id, role_id: test_role.id, privileges_changed: true, scopes_changed: true, current_user_id: @agent.id })
    test_user.reload
    expect(test_user.workspace_privileges.find_by(workspace_id: @account.global_workspace_from_cache.display_id).privileges_adv).to eq({gl: '0', all_g: '0', spec_g: test_role.privileges, res: '0'})
    expect(test_user.agent_groups.map(&:privileges)).to match_array([test_role.privileges])
  end

end
