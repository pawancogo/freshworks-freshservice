class AddApiNameToStateFlows < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE state_flows add column api_name  varchar(255),
                                              add column created_by bigint(20),
                                              add column updated_by bigint(20);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE state_flows drop column api_name,
                                               drop column created_by,
                                               drop column updated_by;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
