# frozen_string_literal: true
class AlterClonedInstance < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE `cloned_instances` MODIFY COLUMN created_by varchar(255),
    												  MODIFY COLUMN updated_by varchar(255),
                                                      MODIFY COLUMN last_sync_by varchar(255);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE `cloned_instances` MODIFY COLUMN created_by bigint(20),
    												  MODIFY COLUMN updated_by bigint(20),
                                                      MODIFY COLUMN last_sync_by bigint(20);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
