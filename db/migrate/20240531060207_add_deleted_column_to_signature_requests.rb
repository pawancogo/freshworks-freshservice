# frozen_string_literal: true
class AddDeletedColumnToSignatureRequests < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = 'ALTER TABLE signature_requests
    drop index index_on_acc_and_req_item_and_email_id,
    add COLUMN deleted BOOLEAN DEFAULT FALSE NOT NULL,
    add index index_on_acc_and_requested_item_and_email_id (account_id, requested_item_id, email_id),
    drop PRIMARY KEY, add PRIMARY KEY (id, account_id);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    alter_query = 'ALTER TABLE signature_requests partition by hash(account_id) partitions 128;'
    MigrationTemplates.execute!('alter_table', sql: alter_query)
  end

  def self.down
    alter_query = 'ALTER TABLE signature_requests REMOVE PARTITIONING;'
    MigrationTemplates.execute!('alter_table', sql: alter_query)
    alter_table_sql = 'ALTER TABLE signature_requests
    drop index index_on_acc_and_requested_item_and_email_id,
    drop COLUMN deleted,
    add unique index index_on_acc_and_req_item_and_email_id (account_id, requested_item_id, email_id),
    drop PRIMARY KEY, add PRIMARY KEY (id);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
