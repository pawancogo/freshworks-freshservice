class CreateHelpdeskResolutionNotes < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    create_table_sql = "CREATE TABLE `helpdesk_resolution_notes` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `notes` mediumtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
      `notes_html` mediumtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
      `account_id` bigint(20) NOT NULL,
      `ticket_id` bigint(20) NOT NULL,
      `user_id` bigint(20) NOT NULL,
      `deleted` boolean DEFAULT false,
      `created_at` datetime DEFAULT NULL,
      `updated_at` datetime DEFAULT NULL,
      PRIMARY KEY (`id`, `account_id`),
      KEY `index_helpdesk_resolution_notes_on_account_id_ticket_id` (`account_id`, `ticket_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", {
      sql: create_table_sql,
      table_name: "helpdesk_resolution_notes"
    })
  end

  def self.down
    alter_table_sql = "DROP TABLE helpdesk_resolution_notes;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end