# frozen_string_literal: true

require 'spec_helper'

RSpec.describe UserFieldRoleUpdate do
  include GroupHelper
  include RolesHelper

  setup :activate_authlogic

  let(:admin_role1) { create_role({ name: 'Admin role 1', role_type: Role::ROLE_TYPES[:admin] }) }
  let(:admin_role2) { create_role({ name: 'Admin role 2', role_type: Role::ROLE_TYPES[:admin] }) }
  let(:role_scope_changes) do
    {
      'view_access_roles' => {
        'add' => [{ 'id' => admin_role1.id, 'name' => admin_role1.name }]
      },
      'edit_access_roles' => {
        'add' => [{ 'id' => admin_role2.id, 'name' => admin_role2.name }]
      }
    }
  end

  let(:role_scope_changes2) do
    {
      'view_access_roles' => {
        'add' => [{ 'id' => admin_role2.id, 'name' => admin_role2.name }],
        'remove' => [{ 'id' => admin_role1.id, 'name' => admin_role1.name }]
      },
      'edit_access_roles' => {
        'add' => [{ 'id' => admin_role1.id, 'name' => admin_role1.name }],
        'remove' => [{ 'id' => admin_role2.id, 'name' => admin_role2.name }]
      }
    }
  end

  before(:each) do
    stub_access_control
  end

  it 'should add view and edit field group privileges' do
    ws_info = {
      workspace_info: [
        { workspace_id: @account.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id, role_type: 2 }] }
      ]
    }
    test_user = add_test_esm_agent(@account, ws_info)
    log_in(test_user)
    UserFieldRoleUpdate.new.perform({ role_scope_changes: role_scope_changes })
    expect(admin_role1.reload.abilities.include?(:view_field_groups)).to be(true)
    expect(admin_role2.reload.abilities.include?(:edit_field_groups)).to be(true)
  end

  it 'should add and remove view edit field group privileges' do
    ws_info = {
      workspace_info: [
        { workspace_id: @account.global_workspace_from_cache.display_id, observer_of: [], member_of: [], roles: [{ role_id: admin_role1.id, role_type: 2 }] }
      ]
    }
    test_user = add_test_esm_agent(@account, ws_info)
    log_in(test_user)
    UserFieldRoleUpdate.new.perform({ role_scope_changes: role_scope_changes })
    expect(admin_role1.reload.abilities.include?(:view_field_groups)).to be(true)
    expect(admin_role2.reload.abilities.include?(:edit_field_groups)).to be(true)
    UserFieldRoleUpdate.new.perform({ role_scope_changes: role_scope_changes2 })
    expect(admin_role1.reload.abilities.include?(:view_field_groups)).to be(false)
    expect(admin_role1.reload.abilities.include?(:edit_field_groups)).to be(true)
    expect(admin_role2.reload.abilities.include?(:edit_field_groups)).to be(false)
    expect(admin_role2.reload.abilities.include?(:view_field_groups)).to be(true)
  end

  it 'should remove view and edit field group privileges without dynamic_role_permissions' do
    # add the privileges
    UserFieldRoleUpdate.new.perform({ role_scope_changes: role_scope_changes })
    # remove the privileges
    remove_changes = {
      'view_access_roles' => {
        'remove' => [{ 'id' => admin_role1.id, 'name' => admin_role1.name }]
      },
      'edit_access_roles' => {
        'remove' => [{ 'id' => admin_role2.id, 'name' => admin_role2.name }]
      }
    }
    UserFieldRoleUpdate.new.perform({ role_scope_changes: remove_changes })
    expect(admin_role1.reload.abilities.include?(:view_field_groups)).to be(false)
    expect(admin_role2.reload.abilities.include?(:edit_field_groups)).to be(false)
  end

  it 'should not remove view and edit field group privileges with dynamic_role_permissions' do
    UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [admin_role1.id], edit_access_role_ids: [admin_role2.id])
    # add the privileges
    UserFieldRoleUpdate.new.perform({ role_scope_changes: role_scope_changes })
    # remove the privileges
    remove_changes = {
      'view_access_roles' => {
        'remove' => [{ 'id' => admin_role1.id, 'name' => admin_role1.name }]
      },
      'edit_access_roles' => {
        'remove' => [{ 'id' => admin_role2.id, 'name' => admin_role2.name }]
      }
    }
    UserFieldRoleUpdate.new.perform({ role_scope_changes: remove_changes })
    expect(admin_role1.reload.abilities.include?(:view_field_groups)).to be(true)
    expect(admin_role2.reload.abilities.include?(:edit_field_groups)).to be(true)
  end
end
