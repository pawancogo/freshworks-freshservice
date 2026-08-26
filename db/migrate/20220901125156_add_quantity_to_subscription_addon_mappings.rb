# frozen_string_literal: true
class AddQuantityToSubscriptionAddonMappings < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    query = 'ALTER TABLE subscription_addon_mappings ADD COLUMN quantity int(11) DEFAULT NULL;'
    MigrationTemplates.execute!('alter_table', sql: query)
  end

  def self.down
    query = 'ALTER TABLE subscription_addon_mappings DROP COLUMN quantity;'
    MigrationTemplates.execute!('alter_table', sql: query)
  end
end
