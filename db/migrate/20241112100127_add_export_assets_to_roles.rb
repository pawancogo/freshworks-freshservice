class AddExportAssetsToRoles < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: [:subscription]) do |account|
        Rails.logger.info("Processing account #{account.id} for adding privilege")
        process_account_roles(account, :add_privilege)
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: [:subscription]) do |account|
        Rails.logger.info("Processing account #{account.id} for removing privilege")
        process_account_roles(account, :remove_privilege)
      end
    end
  end

  private

  def self.process_account_roles(account, action, batch_size = 100)
    account.roles.each_slice(batch_size) do |roles_batch|
      roles_batch.each do |role|
        update_role_privilege(role, action)
      end
    end
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound, StandardError => e
    log_error("Error processing account #{account.id}", e)
    raise e
  end

  def self.update_role_privilege(role, action)
    case action
    when :add_privilege
      if role.abilities.include?(:view_ci) && !role.abilities.include?(:export_ci)
        role.privilege_list = role.abilities + [:export_ci]
        role.save!
        Rails.logger.info("Successfully added export_ci to role #{role.id}")
      end
    when :remove_privilege
      if role.abilities.include?(:view_ci) && role.abilities.include?(:export_ci)
        role.privilege_list = role.abilities - [:export_ci]
        role.save!
        Rails.logger.info("Successfully removed export_ci from role #{role.id}")
      end
    end
  end

  def self.log_error(message, error)
    Rails.logger.error "#{message}: #{error.message}"
    Rails.logger.error error.backtrace.join("\n")
  end
end
