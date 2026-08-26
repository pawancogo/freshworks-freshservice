# frozen_string_literal: true

class CreateCommunicationArtifacts < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE communication_artifacts (
      id bigint unsigned NOT NULL PRIMARY KEY AUTO_INCREMENT,
      communication_id bigint unsigned NOT NULL,
      account_id bigint(20) unsigned NOT NULL,
      workspace_id INTEGER(11) DEFAULT 2,
      artifact_id varchar(255) NOT NULL,
      recording_start_time datetime NOT NULL,
      recording_end_time datetime NOT NULL,
      artifact_type tinyint(2) unsigned NOT NULL DEFAULT 1,
      created_at datetime NOT NULL,
      updated_at datetime NOT NULL,
      KEY `idx_comm_artifacts_on_acc_id_communication_id` (`account_id`, `communication_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8;"
    
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'communication_artifacts'
    })
  end

  def self.down
    drop_table :communication_artifacts
  end
end 