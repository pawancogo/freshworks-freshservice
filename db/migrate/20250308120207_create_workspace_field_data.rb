class CreateWorkspaceFieldData < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `workspace_field_data` (
      `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      `account_id` bigint(20) NOT NULL,
      `workspace_id` bigint(20) NOT NULL,
      `workspace_form_id` bigint(20) NOT NULL,
      `cf_number01` int DEFAULT NULL,
      `cf_number02` int DEFAULT NULL,
      `cf_number03` int DEFAULT NULL,
      `cf_number04` int DEFAULT NULL,
      `cf_number05` int DEFAULT NULL,
      `cf_number06` int DEFAULT NULL,
      `cf_number07` int DEFAULT NULL,
      `cf_number08` int DEFAULT NULL,
      `cf_number09` int DEFAULT NULL,
      `cf_number10` int DEFAULT NULL,
      `cf_number11` int DEFAULT NULL,
      `cf_number12` int DEFAULT NULL,
      `cf_number13` int DEFAULT NULL,
      `cf_number14` int DEFAULT NULL,
      `cf_number15` int DEFAULT NULL,
      `cf_bigint01` bigint DEFAULT NULL,
      `cf_bigint02` bigint DEFAULT NULL,
      `cf_bigint03` bigint DEFAULT NULL,
      `cf_bigint04` bigint DEFAULT NULL,
      `cf_bigint05` bigint DEFAULT NULL,
      `cf_bigint06` bigint DEFAULT NULL,
      `cf_bigint07` bigint DEFAULT NULL,
      `cf_bigint08` bigint DEFAULT NULL,
      `cf_bigint09` bigint DEFAULT NULL,
      `cf_bigint10` bigint DEFAULT NULL,
      `cf_bigint11` bigint DEFAULT NULL,
      `cf_bigint12` bigint DEFAULT NULL,
      `cf_bigint13` bigint DEFAULT NULL,
      `cf_bigint14` bigint DEFAULT NULL,
      `cf_bigint15` bigint DEFAULT NULL,
      `cf_decimal01` decimal(10,2) DEFAULT NULL,
      `cf_decimal02` decimal(10,2) DEFAULT NULL,
      `cf_decimal03` decimal(10,2) DEFAULT NULL,
      `cf_decimal04` decimal(10,2) DEFAULT NULL,
      `cf_decimal05` decimal(10,2) DEFAULT NULL,
      `cf_decimal06` decimal(10,2) DEFAULT NULL,
      `cf_decimal07` decimal(10,2) DEFAULT NULL,
      `cf_decimal08` decimal(10,2) DEFAULT NULL,
      `cf_decimal09` decimal(10,2) DEFAULT NULL,
      `cf_decimal10` decimal(10,2) DEFAULT NULL,
      `cf_date01` datetime DEFAULT NULL,
      `cf_date02` datetime DEFAULT NULL,
      `cf_date03` datetime DEFAULT NULL,
      `cf_date04` datetime DEFAULT NULL,
      `cf_date05` datetime DEFAULT NULL,
      `cf_date06` datetime DEFAULT NULL,
      `cf_date07` datetime DEFAULT NULL,
      `cf_date08` datetime DEFAULT NULL,
      `cf_date09` datetime DEFAULT NULL,
      `cf_date10` datetime DEFAULT NULL,
      `cf_boolean01` tinyint(1) DEFAULT '0',
      `cf_boolean02` tinyint(1) DEFAULT '0',
      `cf_boolean03` tinyint(1) DEFAULT '0',
      `cf_boolean04` tinyint(1) DEFAULT '0',
      `cf_boolean05` tinyint(1) DEFAULT '0',
      `cf_boolean06` tinyint(1) DEFAULT '0',
      `cf_boolean07` tinyint(1) DEFAULT '0',
      `cf_boolean08` tinyint(1) DEFAULT '0',
      `cf_boolean09` tinyint(1) DEFAULT '0',
      `cf_boolean10` tinyint(1) DEFAULT '0',
      `cf_boolean11` tinyint(1) DEFAULT '0',
      `cf_boolean12` tinyint(1) DEFAULT '0',
      `cf_boolean13` tinyint(1) DEFAULT '0',
      `cf_boolean14` tinyint(1) DEFAULT '0',
      `cf_boolean15` tinyint(1) DEFAULT '0',
      PRIMARY KEY (`id`),
      KEY `index_workspace_field_data_on_account_id_and_workspace_id` (`account_id`,`workspace_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_unicode_ci"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'workspace_field_data'
    })

  end

  def self.down
    drop_table_sql = 'DROP TABLE workspace_field_data'
    MigrationTemplates.execute!('alter_table', {
      sql: drop_table_sql })
  end
end
