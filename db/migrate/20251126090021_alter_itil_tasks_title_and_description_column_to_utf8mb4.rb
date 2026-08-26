class AlterItilTasksTitleAndDescriptionColumnToUtf8mb4 < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = 'ALTER TABLE itil_tasks MODIFY title VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin, MODIFY description TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_bin'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE itil_tasks MODIFY title VARCHAR(255) CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci, MODIFY description TEXT CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
