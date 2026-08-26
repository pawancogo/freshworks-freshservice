# Migration will run during GA . Need to run role wise migration to avoid race condition during role updation
class AddOffboardingDashboardPrivilegesToRoles < ActiveRecord::Migration[5.2]
  shard :none

  ROLES_HASH = { "IT Supervisor" => "BUSINESS_TEAM_SUPERVISOR_OFFBOARDING_PRIVILEGES", "Business Team Supervisor" => "BUSINESS_TEAM_SUPERVISOR_OFFBOARDING_PRIVILEGES"}.freeze
  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        role_hash = ROLES_HASH
        account.roles.where('default_role = true AND name in (?)', role_hash.keys).each do |role|
          privilege = Helpdesk::Roles.const_get(role_hash[role.name])
          role.privilege_list = role.abilities | privilege
          role.save!
        end
        Rails.logger.info "Migrated Offboarding Dashboard privileges for Account: #{account.id}"
      end
      puts "****completed for shard: #{shard}****"
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each do |account|
        role_hash = ROLES_HASH
        account.roles.where('default_role = true AND name in (?)', role_hash.keys).each do |role|
          privilege = Helpdesk::Roles.const_get(role_hash[role.name])
          role.privilege_list = role.abilities - privilege
          role.save!
        end
        Rails.logger.info "Migrated Offboarding Dashboard privileges for Account: #{account.id}"
      end
      puts "****completed for shard: #{shard}****"
    end
  end
end
