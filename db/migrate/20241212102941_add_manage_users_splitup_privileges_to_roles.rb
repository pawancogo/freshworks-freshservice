class AddManageUsersSplitupPrivilegesToRoles < ActiveRecord::Migration[6.1]
  shard :none

  WS_ADMIN_MANAGE_USERS_PRIVILEGES = [:manage_workspace, :view_agents, :manage_agents, :delete_agent, :view_roles].freeze #w/o manage_roles
  MANAGE_USERS_SPLITUP_PRIVILEGES = (WS_ADMIN_MANAGE_USERS_PRIVILEGES | [:manage_roles]).freeze

  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        add_new_abilities_to_admin_roles(account)
        Rails.logger.info "Added the new manage_users split up privileges for account: #{account.id}"
      end
      Rails.logger.info "Completed for shard: #{shard}"
    end
  end

  def self.add_new_abilities_to_admin_roles(account)
    # admin_and_data role_type is in non esm accounts
    Account.current.roles.where(role_type: Role::ROLE_TYPES[:admin]).each do |role|
      Rails.logger.info "Processing account: #{account.id}, role: #{role.id}, name: #{role.name}"

      abilities = role.abilities
      next if !abilities.include?(:manage_users) || (abilities & MANAGE_USERS_SPLITUP_PRIVILEGES).any?

      privileges_list = updated_privileges_list(role, abilities)
      role.privilege_list = privileges_list
      role.save!
    end
  end

  def self.updated_privileges_list(role, abilities)
    Rails.logger.info "Updating privileges_list for: #{Account.current.id}, role: #{role.id}, name: #{role.name}"
    return abilities | WS_ADMIN_MANAGE_USERS_PRIVILEGES  if role.default && role.name == 'Workspace Admin'
    abilities | MANAGE_USERS_SPLITUP_PRIVILEGES
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
          remove_new_abilities_from_admin_roles(account)
          Rails.logger.info "Removed the new manage_users split up privileges for Account: #{account.id}"
      end
      Rails.logger.info "Completed for shard: #{shard}"
    end
  end

  def self.remove_new_abilities_from_admin_roles(account)
    # admin_and_data role_type is in non esm accounts
    Account.current.roles.where(role_type: Role::ROLE_TYPES[:admin]).each do |role|
    Rails.logger.info("Removing new privileges from account: #{account.id}, role: #{role.id}, name: #{role.name}")

      abilities = role.abilities
      next if !abilities.include?(:manage_users) || (abilities & MANAGE_USERS_SPLITUP_PRIVILEGES).empty?

      privileges_list = abilities - MANAGE_USERS_SPLITUP_PRIVILEGES
      role.privilege_list = privileges_list
      role.save!
    end
  end
end
