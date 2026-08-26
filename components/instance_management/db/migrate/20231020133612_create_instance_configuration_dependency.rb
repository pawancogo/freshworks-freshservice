# frozen_string_literal: true
class CreateInstanceConfigurationDependency < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `instance_configuration_dependencies` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `configuration_id` bigint(20) NOT NULL,
      `dependent_configuration_id` bigint(20) NOT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!('create_table', {
                                  sql: create_table_sql,
                                  table_name: 'instance_configuration_dependencies'
    })
  end

  def self.down
    alter_table_sql = 'DROP TABLE instance_configuration_dependencies;'
    MigrationTemplates.execute!('alter_table', {sql: alter_table_sql})
  end
end
