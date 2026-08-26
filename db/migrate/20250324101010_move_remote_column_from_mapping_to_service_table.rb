class MoveRemoteColumnFromMappingToServiceTable < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = 'ALTER TABLE instance_services ADD COLUMN is_remote BOOLEAN DEFAULT true NOT NULL'
    MigrationTemplates.execute!('alter_table', sql: sql)
    InstanceService.reset_column_information
    
    sql = 'ALTER TABLE instance_service_module_mappings DROP COLUMN remote_module'
    MigrationTemplates.execute!('alter_table', sql: sql)
    InstanceServiceModuleMapping.reset_column_information

    update_sql = "UPDATE instance_services SET verified = true, is_remote = false WHERE name = 'Freshservice'"

    ActiveRecord::Base.connection.execute(update_sql)
  end

  def self.down
    update_sql = "UPDATE instance_services SET verified = false WHERE name = 'Freshservice'"
    ActiveRecord::Base.connection.execute(update_sql)

    sql = 'ALTER TABLE instance_service_module_mappings ADD COLUMN remote_module BOOLEAN DEFAULT false NOT NULL'
    MigrationTemplates.execute!('alter_table', sql: sql)
    InstanceServiceModuleMapping.reset_column_information

    sql = 'ALTER TABLE instance_services DROP COLUMN is_remote'
    MigrationTemplates.execute!('alter_table', sql: sql)
    InstanceService.reset_column_information
  end
end