class CreateCommunicationChannels < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = "CREATE TABLE communication_channels (
      id bigint unsigned NOT NULL PRIMARY KEY AUTO_INCREMENT,
      communication_id bigint unsigned NOT NULL,
      account_id bigint(20) unsigned NOT NULL,
      workspace_id INTEGER(11) DEFAULT 2,
      channel_type tinyint(2) unsigned NOT NULL,
      notifiers json,
      meta_info json,
      remote_integratable_id varchar(255) DEFAULT NULL,
      created_at datetime NOT NULL,
      updated_at datetime NOT NULL,
      KEY `idx_acc_id_commn_id_rem_integ_id_rem_integ_id` (`account_id`,`communication_id`,`remote_integratable_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8;"
    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'communication_channels'
    })
  end

  def self.down
    drop_table :communication_channels
  end
end
