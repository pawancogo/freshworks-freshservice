class AddCompositePrimaryKeyToContactFieldData < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'ALTER TABLE contact_field_data ADD PRIMARY KEY (id, account_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'ALTER TABLE contact_field_data DROP PRIMARY KEY'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
