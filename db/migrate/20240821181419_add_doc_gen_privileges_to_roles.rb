# Migration will run during GA . Need to run role wise migration to avoid race condition during role updation
class AddDocGenPrivilegesToRoles < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard|
      privileges = Helpdesk::Roles.const_get('GENERATE_DOC_GEN_PRIVILEGE')
      AccountIterator.each(joins: :subscription) do |account|
        account.roles.each do |role|
          abilities = role.abilities
          next unless abilities.include?(:manage_tickets)
          role.privilege_list = abilities | privileges
          role.save!
        end
        Rails.logger.info "Migrated DocGen privileges for Account: #{account.id}"
      end
      puts "****completed for shard: #{shard}****"
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      privileges = Helpdesk::Roles.const_get('GENERATE_DOC_GEN_PRIVILEGE')
      AccountIterator.each do |account|
        account.roles.each do |role|
          abilities = role.abilities
          next unless abilities.include?(:manage_tickets)
          role.privilege_list = abilities - privileges
          role.save!
        end
        Rails.logger.info "Migrated DocGen privileges for Account: #{account.id}"
      end
      puts "****completed for shard: #{shard}****"
    end
  end
end