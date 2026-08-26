# frozen_string_literal: true
class AddIndexToInstanceConfigurationDependency < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE instance_configuration_dependencies
    add index index_ins_config_dep_on_accid_configid (account_id, configuration_id),
    add unique index index_ins_config_dep_on_accid_configid_depconfigid (account_id, configuration_id, dependent_configuration_id);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE instance_configuration_dependencies
    drop index index_ins_config_dep_on_accid_configid,
    drop index index_ins_config_dep_on_accid_configid_depconfigid";
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
