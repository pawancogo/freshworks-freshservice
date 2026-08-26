class EnableEmojisForPortalsDescription < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql_modify_column = "ALTER TABLE portals MODIFY description TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
    MigrationTemplates.execute!("alter_table", sql: sql_modify_column)
  end

  def self.down
    sql_modify_column = "ALTER TABLE portals MODIFY description TEXT CHARACTER SET utf8 COLLATE utf8_general_ci"
    MigrationTemplates.execute!("alter_table", sql: sql_modify_column)
  end
end
