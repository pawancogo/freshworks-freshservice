# frozen_string_literal: true

module ServiceBot::ServiceBotHelper

  def agent_with_manage_ticket_privilege
    role = create_role({ name: Faker::Name.name, privilege_list: %w[manage_tickets], modules_scope: {'tickets_scope' => '0'}})
    add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
  end

  def agent_with_edit_ticket_privilege
    role = create_role({ name: Faker::Name.name, privilege_list: %w[manage_tickets edit_ticket_properties], modules_scope: {'tickets_scope' => '0'}})
    add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
  end

  def agent_with_no_privilege
    role = create_role({ name: Faker::Name.name, privilege_list: %w[publish_solution], modules_scope: {'solutions_scope' => '15'}})
    add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
  end

  def agent_with_reply_privilege
    primary_ws = Workspace.primary_workspace.make_current
    role = create_role({ name: Faker::Name.name, privilege_list: %w[manage_tickets reply_ticket], modules_scope: {'tickets_scope' => '0'}})
    ws_info = {
      workspace_info: [
        { workspace_id: primary_ws.display_id, observer_of: [], name: Faker::Name.name, active: 1, roles: [{ role_id: role.id, role_type: 2  }] }
      ]
    }
    add_agent(@account, ws_info)
  end

  def agent_without_reply_privilege
    primary_ws = Workspace.primary_workspace.make_current
    role = create_role({ name: Faker::Name.name, privilege_list: %w[manage_tickets], modules_scope: {'tickets_scope' => '0'}})
    ws_info = {
      workspace_info: [
        { workspace_id: primary_ws.display_id, observer_of: [], name: Faker::Name.name, active: 1, roles: [{ role_id: role.id, role_type: 2  }] }
      ]
    }
    add_agent(@account, ws_info)
  end

  def set_run_as_user(email)
    @controller.request.headers['run-as-user'] = email
  end

  def user_requester_scope
    add_new_user(@account)
  end

  def deactivated_user
    add_new_user(@account, { deleted: true } )
  end

  def agent_with_view_department_privilege
    role = create_role({ name: Faker::Name.name, privilege_list: %w[view_department]} )
    add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
  end

  def account_admin
    account_admin_role = @account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN)
    @account_admin = add_agent(@account, { role_ids: [account_admin_role.id], privileges: account_admin_role.privileges })
  end
end
