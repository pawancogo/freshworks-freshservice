class CreateHelpdeskTicketResponders < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `helpdesk_ticket_responders` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `ticket_id` bigint(20) NOT NULL,
      `object_id` bigint(20) NOT NULL,
      PRIMARY KEY (`id`),
      UNIQUE KEY `index_on_account_id_ticket_id_and_object_id` (`account_id`,`ticket_id`,`object_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci"
    MigrationTemplates.execute!("create_table", {
                              sql: create_table_sql,
                              table_name: "helpdesk_ticket_responders"
    })
    
  end
  
  def self.down
    alter_table_sql = "DROP TABLE helpdesk_ticket_responders;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end
