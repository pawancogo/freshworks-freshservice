# frozen_string_literal: true
class AddApiNameColumnToContactFields < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE contact_fields ADD api_name VARCHAR(255) DEFAULT NULL,
                       ADD UNIQUE INDEX index_contact_fields_on_account_id_form_id_and_api_name (account_id, contact_form_id, api_name);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE contact_fields DROP api_name,
                        DROP INDEX index_contact_fields_on_account_id_form_id_and_api_name'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end