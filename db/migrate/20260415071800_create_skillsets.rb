# frozen_string_literal: true
class CreateSkillsets < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE skillsets (
      id  bigint(20) unsigned NOT NULL AUTO_INCREMENT,
      account_id bigint(20) NOT NULL,
      name varchar(255) COLLATE utf8mb3_unicode_ci NOT NULL,
      description text COLLATE utf8mb3_unicode_ci DEFAULT NULL,
      meta json,
      workspace_id bigint(20) NOT NULL,
      state tinyint(4) NOT NULL DEFAULT 0,
      status tinyint(4) NOT NULL DEFAULT 0,
      parent_id bigint(20) DEFAULT NULL,
      `default` tinyint(1) NOT NULL DEFAULT 0,
      position int(11) DEFAULT NULL,
      is_latest_version tinyint(1) NOT NULL DEFAULT 1,
      created_by bigint(20) DEFAULT NULL,
      updated_by bigint(20) DEFAULT NULL,
      created_at datetime NOT NULL,
      updated_at  datetime NOT NULL,
      lock_version int(11) NOT NULL DEFAULT 0,
      PRIMARY KEY (id, account_id),
      KEY index_skillsets_on_acc_id_ws_id_status (account_id, workspace_id, status),
      KEY index_skillsets_on_acc_id_ws_id_latest (account_id, workspace_id, is_latest_version),
      UNIQUE KEY index_skillsets_on_acc_id_name_status (account_id, name, status),
      UNIQUE KEY index_skillsets_on_acc_id_parent_id (account_id, parent_id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_unicode_ci
    PARTITION BY HASH(account_id) PARTITIONS 128;"

    MigrationTemplates.execute!('create_table', { sql: create_table_sql, table_name: 'skillsets'})
  end

  def self.down
    sql = 'DROP TABLE `skillsets`'
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
