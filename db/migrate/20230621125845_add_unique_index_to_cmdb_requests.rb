# frozen_string_literal: true
class AddUniqueIndexToCmdbRequests < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      alter_table_sql = 'ALTER TABLE cmdb_requests ADD UNIQUE INDEX index_cmdb_requests_on_account_id_requestable_and_item (account_id, requestable_type, requestable_id, item_type, item_id);'
      MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    rescue => e
      Rails.logger.error("Exception occurred #{e.message}")
    end
  end

  def self.down
    begin
      alter_query = 'ALTER TABLE cmdb_requests DROP INDEX index_cmdb_requests_on_account_id_requestable_and_item;'
      MigrationTemplates.execute!('alter_table', sql: alter_query)
    rescue => e
      Rails.logger.error("Exception occurred #{e.message}")
    end
  end
end
