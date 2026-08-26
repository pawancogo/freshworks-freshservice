class CreateSignatureRequests < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE `signature_requests` (
    `id` bigint(20) NOT NULL AUTO_INCREMENT,
    `account_id` bigint(20) NOT NULL,
    `requested_item_id` bigint(20) NOT NULL,
    `sign_request_id` varchar(255) COLLATE utf8_unicode_ci NOT NULL DEFAULT '',
    `signature_id` varchar(255) COLLATE utf8_unicode_ci NOT NULL DEFAULT '',
    `email_id` varchar(255) COLLATE utf8_unicode_ci NOT NULL DEFAULT '',
    `name` varchar(255) COLLATE utf8_unicode_ci NOT NULL DEFAULT '',
    `state` tinyint(3) unsigned DEFAULT '0',
    `workspace_id` int(11) NOT NULL DEFAULT '2',
    `created_at` datetime DEFAULT NULL,
    `updated_at` datetime DEFAULT NULL,
    `meta_info` json DEFAULT NULL,
    PRIMARY KEY (`id`),
    UNIQUE KEY `index_on_acc_and_req_item_and_tkt_and_email_id` (`account_id`,`requested_item_id`, `email_id`),
    KEY `index_on_acc_sign_req` (`account_id`, `sign_request_id`),
    KEY `index_on_acc_and_req_item_and_tkt` (`account_id`, `requested_item_id`)
    ) ENGINE=InnoDB AUTO_INCREMENT=15 DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"

    MigrationTemplates.execute!("create_table", { sql: create_table_sql, table_name: "signature_requests" })
  end

  def self.down
    alter_table_sql = "DROP TABLE signature_requests;"
    MigrationTemplates.execute!("alter_table", { sql: alter_table_sql })
  end
end