# Migration will run during GA . Need to run role wise migration to avoid race condition during role updation
class AddManageChangeStatusPageMaintenancesToAgentRoles < ActiveRecord::Migration[5.2]
  shard :none

  ROLES_HASH = {
    "IT Supervisor" => Helpdesk::Roles::IT_SUPERVISOR,
    "IT Ops Agent" => Helpdesk::Roles::IT_OPS_AGENT - Helpdesk::Roles::ESM_ADMIN_PRIVILEGES_AS_SYM,
    "Change Manager" => Helpdesk::Roles::CHANGE_MANAGER - Helpdesk::Roles::ESM_ADMIN_PRIVILEGES_AS_SYM
  }.freeze

  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        role_hash = ROLES_HASH
        account.roles.where(default: true, name: role_hash.keys).each do |role|
          begin
            privilege = role_hash[role.name]
            role.privilege_list = privilege
            role.save!
          rescue => e
            Rails.logger.info("[Migration failed]: Account: #{account.id}, Role id: #{role.id}, Error: #{e.backtrace}")
          end
        end
        Rails.logger.info("[Migration Success]: Account: #{account.id}")
      end
      puts "****completed for shard: #{shard}****"
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        role_hash = ROLES_HASH
        account.roles.where(default: true, name: role_hash.keys).each do |role|
          begin
            privilege = role_hash[role.name]
            role.privilege_list = privilege - [:manage_change_status_page_maintenances]
            role.save!
          rescue => e
            Rails.logger.info("[Migration failed]: Account: #{account.id}, Role id: #{role.id}, Error: #{e.backtrace}")
          end
        end
        Rails.logger.info("[Migration Success]: Account: #{account.id}")
      end
      puts "****completed for shard: #{shard}****"
    end
  end
end
