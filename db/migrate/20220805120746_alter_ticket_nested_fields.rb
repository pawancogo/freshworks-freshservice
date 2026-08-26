class AlterTicketNestedFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "alter table helpdesk_nested_ticket_fields ADD COLUMN workspace_id int(11), ADD COLUMN prefered_ff_col varchar(255);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "alter table helpdesk_nested_ticket_fields DROP COLUMN workspace_id, DROP COLUMN prefered_ff_col;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
