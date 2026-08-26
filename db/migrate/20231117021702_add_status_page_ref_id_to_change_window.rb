# frozen_string_literal: true

class AddStatusPageRefIdToChangeWindow < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE itil_change_windows ADD status_page_ref_id bigint(20) DEFAULT NULL'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE itil_change_windows drop status_page_ref_id'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
