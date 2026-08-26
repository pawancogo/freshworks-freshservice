class MigrateEditTpcrPrivilegesToMovePrivileges < ActiveRecord::Migration[6.1]
  shard :none
  PRIVILEGES_TO_REMOVE = [:move_tickets, :move_problems, :move_changes, :move_releases].freeze
  OLD_NEW_PRIVILEGE_MAP = {
    'edit_ticket_properties' => ['move_tickets'],
    'edit_changes' => ['move_changes'],
    'edit_problems' => ['move_problems'],
    'edit_releases' => ['move_releases'],
  }.freeze

  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        migrate_edit_move_privileges(account)
        Rails.logger.info("Migrated edit privileges for account: #{account.id}")
      end
      Rails.logger.info("Completed for shard: #{shard}")
    end
  end

  def self.migrate_edit_move_privileges(account, privilege_map_list=OLD_NEW_PRIVILEGE_MAP)
    Rails.logger.info("Running up migration by adding move privileges for account: #{account.id}")
    return unless Account.current.workspaces_from_cache.length >= Workspace::MULTI_WORKSPACE_LENGTH
    Rails.logger.info("Proceeding with migration as account has multiple workspaces: #{Account.current.workspaces_from_cache.length}")
    account.roles.each do |role|
      privilege_list = role.abilities
      privilege_map_list.each do |old_privilege, new_privileges|
        new_privileges.each do |new_privilege|
          privilege_list += [new_privilege.to_sym] if role.abilities.include?(old_privilege.to_sym) && !role.abilities.include?(new_privilege.to_sym)
        end
      end
      role.privilege_list = privilege_list
      begin
        role.save!
        Rails.logger.info("Update privileges for role #{role.id} with new privileges: #{privilege_list} for account #{Account.current.id}")
      rescue => e
        Rails.logger.error("Error while saving role #{role.id} with new privileges: #{e.message} for account #{Account.current.id}")
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        remove_privileges_from_roles(account)
        Rails.logger.info "Migrated edit privileges for account: #{account.id}"
      end
      Rails.logger.info "Completed for shard: #{shard}"
    end
  end

  def self.remove_privileges_from_roles(account, privileges_to_remove = PRIVILEGES_TO_REMOVE)
    Rails.logger.info("Running down migration by removing move privileges for account: #{account.id}")
    account.roles.each do |role|
      updated_privileges = role.abilities - privileges_to_remove
      next if updated_privileges == role.abilities # skip save if there's no change
      role.privilege_list = updated_privileges
      begin
        role.save!
        Rails.logger.info("Removed privileges for role #{role.id} with privileges: #{updated_privileges} for account #{Account.current.id}")
      rescue => e
        Rails.logger.error("Error while saving role #{role.id} with removing privileges: #{e.message} for account #{Account.current.id}")
      end
    end
  end
end

