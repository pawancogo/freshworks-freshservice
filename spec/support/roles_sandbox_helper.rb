# frozen_string_literal: true

require "#{Rails.root}/spec/support/roles_helper.rb"
module RolesSandboxHelper
  include RolesHelper
  ACTIONS = [:deleted, :modified, :added]

  def role_data
    role_data = {role: {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_role_data")
      if data.empty?
        role_data[:role].delete(action)
      else
       role_data[:role][action] = data
      end
    end
    role_data
  end

  def added_role_data
    added_role_data = {}
    test_role = Role.find_by(name: "Agent")
    agent_role = create_role( {name: "Agent", privilege_list: ["manage_tickets", "edit_ticket_properties", "view_forums", "view_contacts",
                              "view_reports", "", "0", "0", "0", "0" ]} ) unless test_role
    added_role_data.merge!({"#{agent_role.id}.txt": Hash[agent_role.attributes.except("account_id", "created_at", "updated_at")]}) unless test_role
    3.times do
      role = create_role( {name: Faker::Name.name, privilege_list: ["manage_tickets", "edit_ticket_properties", "view_forums", "view_contacts",
                              "view_reports", "", "0", "0", "0", "0" ]} )
    added_role_data.merge!({"#{role.id}.txt": Hash[role.attributes.except("account_id", "created_at", "updated_at")]})
    end
    added_role_data
  end

  def modified_role_data
    role = Account.current.roles.first
    return {} unless role
    old_value = role.description
    role_params = { description: Faker::Lorem.paragraph }
    RoleUpdateService.new({role_params: role_params, role_obj: role}).call ? {"#{role.id}.txt": {description: [old_value , role.description]}} : {}
  end

  def deleted_role_data
    role = Account.current.roles.where.not(name: "Agent").last
    return {} unless role
    deleted_data = {"#{role.id}.txt": Hash[role.attributes.except("account_id", "created_at", "updated_at")]}
    RoleDeleteService.new({role_obj: role}).call ? deleted_data : {}
  end
end
