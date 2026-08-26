# frozen_string_literal: true

class ChangeCmdbContractTypeFieldChoicesPositionToSmallint < ActiveRecord::Migration[6.1]
  shard :none

  def up
    alter_table_sql = "ALTER TABLE cmdb_contract_type_field_choices
                    MODIFY COLUMN position smallint NOT NULL DEFAULT 0"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)

  end

  def down
    alter_table_sql = "ALTER TABLE cmdb_contract_type_field_choices
                    MODIFY COLUMN position tinyint DEFAULT NULL"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
