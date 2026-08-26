# frozen_string_literal: true
class AddItemTypeToCmdbContractItems < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE cmdb_contract_items ADD COLUMN item_type TINYINT UNSIGNED DEFAULT 1 NOT NULL, ADD UNIQUE INDEX acc_id_contract_id_item_type_item_id (account_id, contract_id, item_type, item_id);"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end

  def self.down
    # Drop index first
    drop_index_sql = "ALTER TABLE cmdb_contract_items DROP INDEX acc_id_contract_id_item_type_item_id;"
    MigrationTemplates.execute!("alter_table", { sql: drop_index_sql })
    
    # Then drop column
    drop_column_sql = "ALTER TABLE cmdb_contract_items DROP COLUMN item_type;"
    MigrationTemplates.execute!("alter_table", { sql: drop_column_sql })
  end
end
