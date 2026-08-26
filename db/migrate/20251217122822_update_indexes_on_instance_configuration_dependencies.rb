# frozen_string_literal: true

class UpdateIndexesOnInstanceConfigurationDependencies < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_sql = 'ALTER TABLE instance_configuration_dependencies
                 DROP INDEX index_ins_config_dep_on_accid_configid,
                 ADD INDEX index_ins_config_dep_on_accid_depconfigid (account_id, dependent_configuration_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = 'ALTER TABLE instance_configuration_dependencies
                 DROP INDEX index_ins_config_dep_on_accid_depconfigid,
                 ADD INDEX index_ins_config_dep_on_accid_configid (account_id, configuration_id)'
    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end
