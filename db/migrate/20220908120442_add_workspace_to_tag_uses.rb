class AddWorkspaceToTagUses < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_tag_uses ADD workspace_id int(11), ADD KEY `index_helpdesk_tag_uses_on_accid_wsid_taggable` (`account_id`,`workspace_id`,`taggable_id`,`taggable_type`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_tag_uses drop workspace_id, DROP INDEX `index_helpdesk_tag_uses_on_accid_wsid_taggable`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
