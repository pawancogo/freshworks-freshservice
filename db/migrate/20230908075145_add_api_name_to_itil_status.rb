# frozen_string_literal: true

class AddApiNameToItilStatus < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_statuses add column api_name varchar(255),
                                              add column created_by bigint(20),
                                              add column updated_by bigint(20),
                                              add unique index index_itil_statuses_on_accid_apiname_customtype (account_id, api_name, custom_field_type);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_statuses drop column api_name,
                                               drop column created_by,
                                               drop column updated_by,
                                               drop index index_itil_statuses_on_accid_apiname_customtype;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
