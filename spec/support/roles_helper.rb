# frozen_string_literal: true

module RolesHelper
  ROLE_NAME_WITH_NO_VIEW_FORUM_PRIVILEGE = "test_role_with_no_view_forum_privilege"
  def create_role(params = {})
    test_role = Role.find_by(name: params[:name])
    return test_role if test_role && !params[:create_new]
    role_params = {
      name: params[:name] || Faker::Lorem.characters(number: 30),
      description: Faker::Lorem.paragraph,
      privilege_list: params[:privilege_list]
    }
    role_params[:modules_scope] = params[:modules_scope] if params[:modules_scope].present?
    role_params[:role_type] = params[:role_type] || 0
    RoleCreateService.new({role_params: role_params, options: { perform_validation: false }}).call
  end

  def create_ticket_restricted_role
      role_params = {
        name: Faker::Lorem.characters(number: 30),
        description: Faker::Lorem.paragraph,
            privilege_list: ["manage_tickets",  "edit_ticket_properties", "delete_ticket", "view_forums", "view_contacts", "view_reports", "", "0", "0", "0", "0"]
        }
        RoleCreateService.new({role_params: role_params, options: { perform_validation: false }}).call
  end

  def create_all_restricted_role
      role_params = {
        name: Faker::Lorem.characters(number: 30),
        description: Faker::Lorem.paragraph,
            privilege_list: ["manage_tickets", "edit_ticket_properties", "delete_ticket", "view_forums", "view_contacts", "view_reports", "", "0", "0", "0", "0", "view_changes", "edit_changes", "view_problems", "edit_problems", "view_releases", "edit_releases", "manage_ticket_tasks"]
        }
        RoleCreateService.new({role_params: role_params, options: { perform_validation: false }}).call
  end

  def create_role_without_ticket_tasks(options = {})
    role_params = {
      name: Faker::Lorem.characters(number: 30),
      description: Faker::Lorem.paragraph,
      role_type: options[:role_type] || Role::ROLE_TYPES[:data],
            privilege_list: ["manage_tickets", "edit_ticket_properties", "delete_ticket", "view_forums", "view_contacts", "view_reports", "", "0", "0", "0", "0", "view_changes", "edit_changes", "view_problems", "edit_problems", "view_releases", "edit_releases"]
        }
        RoleCreateService.new({role_params: role_params, options: { perform_validation: false }}).call
  end

  def create_ticket_group_role
    role_params = {
      name: Faker::Lorem.characters(number: 30),
      description: Faker::Lorem.paragraph,
            privilege_list: ["manage_tickets", "edit_ticket_properties", "delete_ticket", "view_forums", "view_contacts", "view_reports", "", "0", "0", "0", "0" ]
    }
    RoleCreateService.new({role_params: role_params, options: { perform_validation: false }}).call
  end

  def verify_user_privileges(user, privileges)
    privileges.each do |privilege|
      next if privilege.blank? || privilege == "0"
      res = user.privilege?(privilege.to_sym)
      return false unless res
    end
    return true
  end
end
