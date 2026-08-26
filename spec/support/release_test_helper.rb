module ReleaseTestHelper
  include GroupHelper
  include EmailConfigsHelper
  include JsonPattern

  def release_pattern(expected_output = {}, ignore_extra_keys = true, release)
    description_html = format_html(release, expected_output[:description]) if expected_output[:description]
    puts response.body
    if request[:action]=="update" || request[:action]=="create"
      release.reload
    end
    {
      release: {
        description_text: release.description || nil,
        description: release.description_html || nil,
        id: release.display_id || nil,
        group_id:  expected_output[:group_id] || release.group_id || nil,
        priority:  expected_output[:priority] || release.priority ||nil,
        status: expected_output[:status] || release.status || nil,
        subject:  expected_output[:subject] || release.subject || nil,
        department_id: expected_output[:department_id] || release.department_id || nil,
        agent_id: expected_output[:agent_id] || release.owner_id || nil,
        custom_fields: expected_output[:custom_fields] || {},
        release_type:  expected_output[:release_type] || release.release_type || nil,
        planned_start_date: expected_output[:planned_start_date] || release.planned_start_date || nil,
        planned_end_date: expected_output[:planned_end_date] || release.planned_end_date || nil,
        work_start_date: expected_output[:work_start_date] || release.work_start_date || nil,
        work_end_date: expected_output[:work_end_date] || release.work_end_date || nil,
        planning_fields: expected_output[:planning_fields] || {},
        created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        category: expected_output[:category] || release.category || nil,
        sub_category: expected_output[:sub_category] || release.sub_category || nil,
        item_category: expected_output[:item_category] || release.item_category || nil,
        associated_change_ids: expected_output[:associated_change_ids] || []
      }
    }
  end

  def build_access_control_items
    stub_access_control
    @view_releases_role = create_role({name: "view_releases_role", privilege_list: [:view_releases] })
    @manage_releases_role = create_role({name: "manage_releases_role", privilege_list: [:view_releases, :manage_releases] })
    @delete_releases_role = create_role({name: "delete_releases_role", privilege_list: [:view_releases, :manage_releases, :delete_releases] })
    @privileged_group  = create_group(@account, {name: "Release View Group"})
    @unprivileged_group = create_group(@account, {name: "Release Edit Group"})
    @member_group = create_group(@account, {name: "Release Member Group"})
    @groups = [@privileged_group.id, @unprivileged_group.id, @member_group.id]

    @view_spec_group_agent = add_test_agent(@account, { member_of: [@privileged_group.id, @unprivileged_group.id], user_roles_attributes: [{role_id: @view_releases_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @privileged_group.id}] })
    @edit_spec_group_agent = add_test_agent(@account, { member_of: [@privileged_group.id, @unprivileged_group.id], user_roles_attributes: [{role_id: @manage_releases_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @privileged_group.id}] })
    @delete_spec_group_agent = add_test_agent(@account, { member_of: [@privileged_group.id, @unprivileged_group.id], user_roles_attributes: [{role_id: @delete_releases_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: @privileged_group.id}] })
        
    @view_restricted_agent  = add_test_agent(@account, { member_of: @groups, user_roles_attributes: [{role_id: @view_releases_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] })
    @edit_restricted_agent = add_test_agent(@account, { member_of: @groups, user_roles_attributes: [{role_id: @manage_releases_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] })
    @delete_restricted_agent = add_test_agent(@account, { member_of: @groups, user_roles_attributes: [{role_id:@delete_releases_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]}] })

    @view_member_group_agent = add_test_agent(@account, { member_of: @groups, user_roles_attributes: [{role_id: @view_releases_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}] })
    @edit_member_group_agent = add_test_agent(@account, { member_of: @groups, user_roles_attributes: [{role_id: @manage_releases_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}] })
    @delete_member_group_agent = add_test_agent(@account, { member_of: @groups, user_roles_attributes: [{role_id: @delete_releases_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"]}] })
  ensure
    unstub_access_control
  end
end
