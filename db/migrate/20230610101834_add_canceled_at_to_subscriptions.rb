# frozen_string_literal: true
class AddCanceledAtToSubscriptions < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE subscriptions ADD cancelled_at datetime DEFAULT NULL;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE subscriptions drop cancelled_at;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def post_migration_script
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: :subscription, conditions: "(subscriptions.state = 'suspended' AND subscriptions.cancelled_at IS NULL)")  do |account|
        subscription = account.subscription
        subscription.update_columns(cancelled_at: subscription.updated_at)
        account.clear_subscription_from_cache
      end
    end
  end
end
