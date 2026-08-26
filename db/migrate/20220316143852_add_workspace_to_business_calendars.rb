class AddWorkspaceToBusinessCalendars < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE business_calendars ADD workspace_id int(11), ADD UNIQUE KEY `index_on_acc_id&name&ws_id` (`account_id`,`name`,`workspace_id`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE business_calendars drop workspace_id, DROP INDEX `index_on_acc_id&name&ws_id`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end