class AddGroupIdToItilCollabs < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_collabs ADD group_id bigint(20) NOT NULL DEFAULT 0,
    drop index index_itil_collabs_on_account_and_channel_and_context,
    add unique index index_itil_collabs_on_account_and_channel_and_context_and_group(account_id, channel, context_id, context_type, group_id)"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_collabs drop group_id,
    drop index index_itil_collabs_on_account_and_channel_and_context_and_group,
    add unique index index_itil_collabs_on_account_and_channel_and_context(account_id, channel, context_id, context_type)"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
