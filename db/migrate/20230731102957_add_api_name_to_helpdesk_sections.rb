class AddApiNameToHelpdeskSections < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE helpdesk_sections add column api_name  varchar(255),
                                              add column created_by bigint(20),
                                              add column updated_by bigint(20),
                                              add unique index index_sections_on_accid_apiname_fid_ftype (account_id, api_name, field_id, field_type);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE helpdesk_sections drop column api_name,
                                               drop column created_by,
                                               drop column updated_by,
                                               drop index index_sections_on_accid_apiname_fid_ftype;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
