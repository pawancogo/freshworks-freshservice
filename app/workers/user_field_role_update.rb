# frozen_string_literal: true

class UserFieldRoleUpdate < BaseWorker
  sidekiq_options queue: :user_field_role_update, retry: 3

  def perform(args)
    role_scope_changes = args[:role_scope_changes]
    set_current_user(args)
    update_or_destroy_role_privilege(role_scope_changes['view_access_roles'] ||= {}, role_scope_changes['edit_access_roles'] ||= {})
  end

  private

  def update_or_destroy_role_privilege(view_access_roles, edit_access_roles)
    begin
      # Initialize keys with empty arrays if not present
      view_access_roles_defaults = initialize_role_access_roles(view_access_roles)
      edit_access_roles_defaults = initialize_role_access_roles(edit_access_roles)

      # Extract role IDs
      view_role_ids = extract_role_ids(view_access_roles_defaults)
      edit_role_ids = extract_role_ids(edit_access_roles_defaults)

      # Fetch and update roles
      update_roles(view_role_ids, :view_field_groups)
      update_roles(edit_role_ids, :edit_field_groups)
    rescue => e
      # :nocov:
      Rails.logger.error "Exception in updating user field privilege for account: #{Account.current.id}, error_message: #{e.message}"
      # :nocov:
    end
  end

  def initialize_role_access_roles(access_roles)
    access_roles['remove'] ||= []
    access_roles['add'] ||= []
    access_roles
  end

  def extract_role_ids(access_roles)
    {
      remove_ids: access_roles['remove'].map { |role| role['id'] },
      add_ids: access_roles['add'].map { |role| role['id'] }
    }
  end

  def update_roles(role_ids, field_group)
    remove_ids = role_ids[:remove_ids]
    add_ids = role_ids[:add_ids]

    roles = Role.where(id: remove_ids + add_ids)

    roles.each do |role|
      action = remove_ids.include?(role.id) ? :remove : :add
      update_role(role, action, field_group)
    end
  end

  def update_role(role, action, privilege)
    role.privileges = privileges_mask(role, action, privilege)
    role.privileges_will_change! # This informs ActiveRecord that the privileges attribute has been modified, which will cause saved_change_to_privileges? to return true
    RoleUpdateService.new({role_obj: role}).call
  end

  def privileges_mask(role, action, privilege)
    privilege_data = case action
                      when :add
                        role.abilities | [privilege]
                      when :remove
                        role.abilities - [privilege] unless role.dynamic_role_permissions.pluck(:privilege).include?(PRIVILEGES[privilege])
      # :nocov:
    end
    privilege_data ||= role.abilities
    # :nocov:
    (privilege_data & PRIVILEGES_BY_NAME).map { |r| 2**PRIVILEGES[r] }.sum
  end
end
