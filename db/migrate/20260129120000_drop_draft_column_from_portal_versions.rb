# frozen_string_literal: true

class DropDraftColumnFromPortalVersions < ActiveRecord::Migration[7.0]
  shard :none

  def self.up
    alter_sql = <<~SQL
      ALTER TABLE portal_versions
      DROP INDEX idx_portal_versions_account_portal_user_draft,
      DROP COLUMN draft
    SQL

    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end

  def self.down
    alter_sql = <<~SQL
      ALTER TABLE portal_versions
      ADD COLUMN draft TINYINT(1) NOT NULL DEFAULT 0,
      ADD INDEX idx_portal_versions_account_portal_user_draft (account_id, portal_id, published_by_id, draft)
    SQL

    MigrationTemplates.execute!('alter_table', sql: alter_sql)
  end
end

