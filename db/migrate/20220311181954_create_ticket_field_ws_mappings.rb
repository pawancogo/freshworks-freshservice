class CreateTicketFieldWsMappings < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `helpdesk_ticket_field_ws_mapping` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `field_id` bigint(20) NOT NULL,
      `workspace_id` INTEGER(11) DEFAULT NULL,
      `position` INTEGER(11) DEFAULT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_mapping_on_acc_and_field_and_ws` (`account_id`,`field_id`, `workspace_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
    MigrationTemplates.execute!("create_table", {
                                  sql: create_table_sql,
                                  table_name: "helpdesk_ticket_field_ws_mapping"
    })
  end

  def self.down
    alter_table_sql = "DROP TABLE helpdesk_ticket_field_ws_mapping;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
