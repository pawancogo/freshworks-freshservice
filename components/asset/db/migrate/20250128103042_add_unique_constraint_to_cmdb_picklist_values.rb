# frozen_string_literal: true
class AddUniqueConstraintToCmdbPicklistValues < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    alter_table_sql = 'ALTER TABLE cmdb_picklist_values ADD UNIQUE INDEX index_cmdb_picklist_values_on_account_pickable_value_type(account_id, pickable_id, pickable_type, value);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE cmdb_picklist_values DROP INDEX index_cmdb_picklist_values_on_account_pickable_value_type;'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
