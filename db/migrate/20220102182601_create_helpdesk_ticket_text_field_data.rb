class CreateHelpdeskTicketTextFieldData < ActiveRecord::Migration[5.2]
  shard :none
  
  def up
    sql = "CREATE TABLE `helpdesk_ticket_text_field_data` (
        `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        `ticket_id` bigint(20) NOT NULL,
        `account_id` bigint(20) NOT NULL,
        `cpf_01` text,
        `cpf_02` text,
        `cpf_03` text,
        `cpf_04` text,
        `cpf_05` text,
        `cpf_06` text,
        `cpf_07` text,
        `cpf_08` text,
        `cpf_09` text,
        `cpf_10` text,
        `text_blob` JSON,
        `paragraph_blob` JSON,
        PRIMARY KEY (`id`, `account_id`),
        KEY `index_helpdesk_ticket_text_field_data_ticket_id_account_id` (`account_id`, `ticket_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci
        PARTITION BY HASH(account_id) PARTITIONS 128;"
    MigrationTemplates.execute!('create_table', { sql: sql, table_name: 'helpdesk_ticket_text_field_data' })
  end

  def down
    drop_table :helpdesk_ticket_text_field_data
  end
end