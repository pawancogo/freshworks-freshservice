class AddUniqueConstraintToHelpdeskPicklistValuesAndItilSharedPicklistValues < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_picklist_values ADD UNIQUE index_account_id_pickable_type_pickable_id_value (`account_id`, `pickable_type`, `pickable_id`, `value`)"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    alter_table_sql = "ALTER TABLE itil_shared_picklist_values ADD UNIQUE index_account_id_shareable_id_shareable_type_value (`account_id`, `shareable_id`, `shareable_type`, `value`)"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_picklist_values DROP INDEX index_account_id_pickable_type_pickable_id_value"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    alter_table_sql = "ALTER TABLE itil_shared_picklist_values DROP INDEX index_account_id_shareable_id_shareable_type_value"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
