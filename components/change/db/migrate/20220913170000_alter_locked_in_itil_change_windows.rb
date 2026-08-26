# frozen_string_literal: true

class AlterLockedInItilChangeWindows < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    query = 'ALTER TABLE itil_change_windows MODIFY locked tinyint(1) DEFAULT 0;'
    MigrationTemplates.execute!('alter_table', sql: query)
  end

  def self.down
  end
end
