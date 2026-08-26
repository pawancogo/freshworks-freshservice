class AddPlannedFieldsToReleases < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql_add_columns = "ALTER TABLE itil_releases
     ADD COLUMN planned_effort INTEGER(11),
     DROP INDEX index_itil_releases_on_owner_id_and_account_id,
     ADD INDEX index_itil_releases_on_owner_id_account_id_status (`owner_id`, `account_id`, `status`);"
 
    MigrationTemplates.execute!("alter_table", sql: sql_add_columns)
  end

  def self.down
    sql_delete_columns = "ALTER TABLE itil_releases
     DROP COLUMN planned_effort,
     DROP INDEX index_itil_releases_on_owner_id_account_id_status,
     ADD INDEX index_itil_releases_on_owner_id_and_account_id (`owner_id`, `account_id`);"
    
    MigrationTemplates.execute!("alter_table", sql: sql_delete_columns)
  end
end
