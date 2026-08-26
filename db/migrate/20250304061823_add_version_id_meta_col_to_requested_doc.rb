class AddVersionIdMetaColToRequestedDoc < ActiveRecord::Migration[6.1]
	shard :none

	def self.up
	  create_column_sql = 'ALTER TABLE catalog_requested_documents ADD COLUMN version_id int(11) DEFAULT NULL, ADD COLUMN `meta` JSON, ADD UNIQUE KEY `index_req_doc_on_acc_ticket_version` (`account_id`, `requested_item_id`, `version_id`);'
	  MigrationTemplates.execute!('alter_table', sql: create_column_sql)
	end

	def self.down
	  drop_column_sql = 'ALTER TABLE catalog_requested_documents DROP INDEX `index_req_doc_on_acc_ticket_version`, DROP COLUMN version_id, DROP COLUMN `meta`;'
	  MigrationTemplates.execute!('alter_table', sql: drop_column_sql)
	end
end
