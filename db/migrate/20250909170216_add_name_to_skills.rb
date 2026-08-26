class AddNameToSkills < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = 'ALTER TABLE `skills` ADD COLUMN `name` varchar(255) DEFAULT NULL'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE `skills` DROP COLUMN `name`'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
