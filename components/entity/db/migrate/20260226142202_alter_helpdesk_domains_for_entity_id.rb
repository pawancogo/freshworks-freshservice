# frozen_string_literal: true

class AlterHelpdeskDomainsForEntityId < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    MigrationTemplates.execute!(
      'alter_table',
      sql: <<~SQL.squish
        ALTER TABLE `helpdesk_permissible_domains`
          ADD COLUMN `entity_id` bigint(20) DEFAULT NULL,
          ADD INDEX `index_helpdesk_permissible_domains_on_acc_id_entity_id_domain` (`account_id`, `entity_id`, `domain`)
      SQL
    )
  end

  def self.down
    MigrationTemplates.execute!(
      'alter_table',
      sql: <<~SQL.squish
        ALTER TABLE `helpdesk_permissible_domains`
          DROP INDEX `index_helpdesk_permissible_domains_on_acc_id_entity_id_domain`,
          DROP COLUMN `entity_id`
      SQL
    )
  end
end
