RSpec.shared_context "setup asset roles and items" do
    include_context "access control account setup"
    # create roles
    let(:view_ci_role) { create_role({ name: "view_ci_role", privilege_list: [:view_ci] }) }
    let(:manage_ci_role) { create_role({ name: "manage_ci_role", privilege_list: [:view_ci, :manage_ci] }) }
    let(:delete_ci_role) { create_role({ name: "delete_ci_role", privilege_list: [:view_ci, :manage_ci, :delete_ci] }) }
    let(:import_asset_role) { create_role({name: "import_assets_role", privilege_list:  [:view_admin, :manage_configuration_settings] }) }
    # create agents
    let(:view_spec_group_agent) do
        roles = [{role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: privileged_group.id},
                    {role_id: import_asset_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}]
        add_test_agent(@account, { group_id: [privileged_group.id, unprivileged_group.id], user_roles_attributes: roles })
    end
    let(:edit_spec_group_agent) do
        roles = [{role_id: manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: privileged_group.id},
                    {role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: unprivileged_group.id},
                    {role_id: import_asset_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}]
        add_test_agent(@account, { group_id: [privileged_group.id, unprivileged_group.id], user_roles_attributes: roles })
    end
    let(:delete_spec_group_agent) do
        roles = [{role_id: delete_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: privileged_group.id},
                    {role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: unprivileged_group.id}]
        add_test_agent(@account, { group_id: [privileged_group.id, unprivileged_group.id], user_roles_attributes: roles })
    end
    let(:view_member_group_agent) { add_test_agent(@account, { group_id: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}] })}
    let(:edit_member_group_agent) { add_test_agent(@account, { group_id: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{role_id: manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}] })}
    let(:view_restricted_agent) { add_test_agent(@account, { group_id: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{role_id: view_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}, {role_id: import_asset_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}] })}
    let(:edit_restricted_agent) { add_test_agent(@account, { group_id: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{role_id: manage_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}, {role_id: import_asset_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}] })}
    let(:delete_restricted_agent) { add_test_agent(@account, { group_id: [privileged_group.id, unprivileged_group.id, member_group.id], user_roles_attributes: [{role_id: delete_ci_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] })}
    #create assets
    let(:privileged_group_asset) { create_config_item({ group_id: privileged_group.id })}
    let(:unprivileged_group_asset) { create_config_item({ group_id: unprivileged_group.id }) }
    let(:member_group_asset) { create_config_item({ group_id: member_group.id }) }
    let(:unassigned_asset) { create_config_item }
    let(:update_params) { { name: Faker::Name.name, description: Faker::Lorem.sentence(word_count: 3) } }
end