class AddIndexWithWorkspaceOnTagUses < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = <<~SQL.squish
      ALTER TABLE helpdesk_tag_uses DROP INDEX index_helpdesk_tag_uses_on_account_id_tag_id,
        ADD INDEX index_on_account_id_tag_id_workspace_id(account_id, tag_id, workspace_id);
    SQL
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = <<~SQL.squish
      ALTER TABLE helpdesk_tag_uses DROP INDEX index_on_account_id_tag_id_workspace_id,
        ADD INDEX index_helpdesk_tag_uses_on_account_id_tag_id(account_id, tag_id);
    SQL
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
