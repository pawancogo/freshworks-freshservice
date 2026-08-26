class CreateUserFieldGroups < ActiveRecord::Migration[5.2]

  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `user_field_groups` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `name` varchar(255) NOT NULL,
      `label` varchar(255) NOT NULL,
      `form_id` bigint(20) NOT NULL,
      `default` tinyint(1) DEFAULT 0,
      `visibility` int(11) DEFAULT NULL,
      `api_name` varchar(255) DEFAULT NULL,
      `created_by` bigint(20) DEFAULT NULL,
      `updated_by` bigint(20) DEFAULT NULL,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
       PRIMARY KEY (`id`, `account_id`),
       UNIQUE KEY `index_user_field_groups_on_acc_form_id_name` (`account_id`, `form_id`, `name`),
       UNIQUE KEY `index_user_field_groups_on_acc_form_id_api_name` (`account_id`, `form_id`, `api_name`),
       UNIQUE KEY `index_user_field_groups_on_acc_form_id_label` (`account_id`, `form_id`, `label`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", {
                                  sql: create_table_sql,
                                  table_name: "user_field_groups"
    })
  end

  def self.down
    alter_table_sql = "DROP TABLE user_field_groups;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
