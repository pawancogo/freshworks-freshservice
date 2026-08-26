# frozen_string_literal: true
class CreateDynamicRolePermissions < ActiveRecord::Migration[5.2]
  shard :none
  
  def self.up
    create_table_sql = "CREATE TABLE `dynamic_role_permissions` (
    `id` bigint(20) NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) NOT NULL,
    `resource_type` varchar(255) NOT NULL,
    `resource_id` bigint(20) NOT NULL,
    `privilege` int(11) NOT NULL,
    `role_id` bigint(20) NOT NULL,
    `created_at` datetime DEFAULT NULL,
    `updated_at` datetime DEFAULT NULL,
    PRIMARY KEY (`id`, `account_id`),
    UNIQUE KEY `index_on_acc_res_type_res_id_priv_role_id` (`account_id`, `resource_type`, `resource_id`, `privilege`, `role_id`)
    ) ENGINE=InnoDB AUTO_INCREMENT=15 DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"

    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'dynamic_role_permissions' })
  end

  def self.down
    alter_table_sql = 'DROP TABLE dynamic_role_permissions;'
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
