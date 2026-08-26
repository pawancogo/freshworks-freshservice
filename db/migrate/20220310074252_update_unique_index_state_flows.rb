class UpdateUniqueIndexStateFlows < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql ='alter table state_flows add column condition_data_value int
                      generated always as
                      ( case when condition_data ->> "$[0].value" = "null" then 0
                        else condition_data ->> "$[0].value"
                      end),
                      drop index index_state_flows_name_unique,
                      add unique index index_state_flows_name_unique (account_id, status , name, condition_data_value);'
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql )
  end

  def self.down
    alter_table_sql ='alter table state_flows DROP INDEX index_state_flows_name_unique,
                      add unique index index_state_flows_name_unique (account_id, status , name),
                      drop column condition_data_value;'
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end