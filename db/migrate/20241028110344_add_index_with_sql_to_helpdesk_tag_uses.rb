class AddIndexWithSqlToHelpdeskTagUses < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_tag_uses ADD UNIQUE INDEX `index_helpdesk_tag_uses_on_accid_wsid_tagid_taggable` (`account_id`, `workspace_id`, `tag_id`, `taggable_id`, `taggable_type`);"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql, table_name: 'helpdesk_tag_uses' })
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_tag_uses DROP INDEX `index_helpdesk_tag_uses_on_accid_wsid_tagid_taggable`;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql, table_name: 'helpdesk_tag_uses' })
  end
end
