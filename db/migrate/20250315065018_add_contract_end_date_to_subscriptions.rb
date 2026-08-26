class AddContractEndDateToSubscriptions < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = 'ALTER TABLE subscriptions ADD COLUMN contract_end_date datetime DEFAULT NULL;'
    MigrationTemplates.execute!('alter_table', sql: sql)
    flush_subscription_cache
  end

  def self.down
    sql = 'ALTER TABLE subscriptions DROP COLUMN contract_end_date;'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.flush_subscription_cache
    Sharding.run_on_all_replicas do
      AccountIterator.each(batch_size: 500, joins: :subscription) do |account|
        account.clear_subscription_from_cache
      end
    end
  end
end