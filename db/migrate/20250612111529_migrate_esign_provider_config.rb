class MigrateEsignProviderConfig < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        begin
          insert_config_mappings(account)
          sleep 0.1          
          Rails.logger.info "Esign Provider config Successfully populated for account #{account.id} on shard #{shard}"
        rescue => e
          puts "Error While populate Esign Provider config for account #{account.id} on shard #{shard}: #{e.message}\n#{e.backtrace.join("\n")}"
          Rails.logger.info("Error While populate Esign Provider config for account #{account.id} on shard #{shard}: #{e.message}\n#{e.backtrace.join("\n")}")
        end
        ActiveRecord::Base.connection.execute('INSERT INTO schema_migrations VALUES (20250612111529);')
      end
    end
  end

  def self.insert_config_mappings(account)
    account.workspaces.where.not(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).each do |workspace|
      workspace.make_current
      workspace.update_esign_settings
    end
  end
end
