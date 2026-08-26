# frozen_string_literal: true

class AddApiNameToItilPicklistValue < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_picklist_values add column api_name varchar(512),
                                              add column created_by bigint(20),
                                              add column updated_by bigint(20);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_picklist_values drop column api_name,
                                               drop column created_by,
                                               drop column updated_by;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
