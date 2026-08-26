# frozen_string_literal: true

class AddAdditionalInfoToTopics < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    sql = 'ALTER TABLE topics ADD COLUMN additional_config TEXT, ADD COLUMN visible_in_portal boolean default TRUE, ADD COLUMN grouped_visibility_options TINYINT(4) UNSIGNED;'
    MigrationTemplates.execute!("alter_table", sql: sql)
  end
  def self.down
    sql = 'ALTER TABLE topics drop COLUMN additional_config, drop COLUMN visible_in_portal, drop COLUMN grouped_visibility_options;'
    MigrationTemplates.execute!("alter_table", sql: sql)
  end
end
