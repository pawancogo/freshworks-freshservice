# frozen_string_literal: true
# db/migrate/20250127084040_create_task_forms.rb
class CreateTaskForms < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    create_table_sql = "CREATE TABLE `task_forms` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `account_id` bigint(20) NOT NULL,
        `version` int,
        `service_form_id` varchar(255),
        `task_id` bigint(20) NOT NULL,
        `active` boolean DEFAULT false,
        `created_at` datetime NOT NULL,
        `updated_at` datetime NOT NULL,
        PRIMARY KEY (`id`),
        UNIQUE KEY `index_task_forms_on_account_id_and_task_id` (`account_id`, `task_id`)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
      MigrationTemplates.execute!('create_table', {
        sql: create_table_sql,
        table_name: 'task_forms'
      })
  end

  def self.down
    drop_table_sql = "DROP TABLE `task_forms`;"
    MigrationTemplates.execute!('alter_table', { sql: drop_table_sql })
  end
end
