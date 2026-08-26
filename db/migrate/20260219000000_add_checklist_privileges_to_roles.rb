class AddChecklistPrivilegesToRoles < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Rails.logger.info("7a046904421f7746c14704e79540d561") # to track the logs
    stop_key = "add_new_checklist_privileges:stop_key"
    processed_accounts_key = "add_new_checklist_privileges:prod"
    expiry = 259200

    Sharding.run_on_all_shards do |shard|
      last_processed_id = BaseRedis.get_value_from_hash_key(processed_accounts_key, shard).to_i
      break if BaseRedis.get_key(stop_key).to_i.eql?(1)
      break if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard)

      AccountIterator.each(joins: :subscription, conditions: ['accounts.id > ?', last_processed_id]) do |account|
        begin
          break if BaseRedis.get_key(stop_key).to_i.eql?(1)
          break if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard)
          
          add_new_checklist_privileges(account)
          BaseRedis.add_to_hash_with_expiry(processed_accounts_key, shard, account.id, expiry)
        rescue => e
          Rails.logger.error "Error adding new checklist privileges to account #{account.id} on shard #{shard}: #{e.message} - #{e.backtrace.join("\n")}"
        end
      end
    end
  end

  def self.add_new_checklist_privileges(account)
    roles_added = false
    account.roles.each do |role|
      abilities = role.abilities
      new_privileges = []
      new_privileges += [:view_checklist_template, :create_checklist_template, :edit_checklist_template, :delete_checklist_template, :manage_checklist_template_mappings] if abilities.include?(:edit_service_catalog)
      new_privileges += [:manage_checklist] if abilities.include?(:edit_ticket_properties)
      if new_privileges.present?
        roles_added = true
        role.privilege_list = abilities | new_privileges
        role.save!
      end
    rescue => e
      Rails.logger.error "Error adding new checklist privileges to Role: #{role&.id} (#{role&.name}) in Account: #{account.id}: #{e.message} - #{e.backtrace.join("\n")}"
    end
    Rails.logger.info "Added new checklist privileges for account #{account.id}" if roles_added.present?
  end
end
