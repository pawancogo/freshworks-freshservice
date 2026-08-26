# frozen_string_literal: true
class UpdateAssetAssignmentHistory < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    create_column_sql = "ALTER TABLE asset_assignment_histories
    MODIFY COLUMN assigned_by bigint(20) unsigned,
    MODIFY COLUMN unassigned_by bigint(20) unsigned,
    ADD COLUMN assigned_by_source_id bigint(20) unsigned NOT NULL DEFAULT #{Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID},
    ADD COLUMN unassigned_by_source_id bigint(20) unsigned DEFAULT #{Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID};"
    MigrationTemplates.execute!('alter_table', sql: create_column_sql)
    
    update_column_sql = "ALTER TABLE asset_assignment_histories
    MODIFY COLUMN assigned_by_source_id bigint(20) unsigned NOT NULL,
    MODIFY COLUMN unassigned_by_source_id bigint(20) unsigned;"
    MigrationTemplates.execute!('alter_table', sql: update_column_sql)
  end

  def self.down
    drop_column_sql = "ALTER TABLE asset_assignment_histories
    MODIFY COLUMN assigned_by bigint(20),
    MODIFY COLUMN unassigned_by bigint(20),
    DROP COLUMN assigned_by_source_id,
    DROP COLUMN unassigned_by_source_id;"
    MigrationTemplates.execute!('alter_table', sql: drop_column_sql)
  end
end
