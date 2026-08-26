# frozen_string_literal: true
class AlterSurveysNameColumnToUtf8mb4 < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql = 'ALTER TABLE surveys MODIFY name VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = 'ALTER TABLE surveys MODIFY name VARCHAR(255) CHARACTER SET utf8 COLLATE utf8_unicode_ci'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
