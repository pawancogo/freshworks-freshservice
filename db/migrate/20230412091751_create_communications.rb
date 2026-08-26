class CreateCommunications < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_table_sql = 'CREATE TABLE communications (
      id bigint unsigned NOT NULL PRIMARY KEY AUTO_INCREMENT,
      account_id bigint(20) unsigned NOT NULL,
      workspace_id INTEGER(11) DEFAULT 2,
      object_id bigint unsigned NOT NULL,
      object_type tinyint(2) unsigned NOT NULL,
      sender_id bigint unsigned NOT NULL,
      sender_email varchar(255),
      subject varchar(255) DEFAULT NULL,
      created_at datetime NOT NULL,
      updated_at datetime NOT NULL,
      KEY `index_communications_on_acc_id_object_type_object_id` (`account_id`,`object_type`,`object_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8;'

    MigrationTemplates.execute!('create_table', {
      sql: create_table_sql,
      table_name: 'communications'
    })
  end

  def self.down
    drop_table :communications
  end
end
