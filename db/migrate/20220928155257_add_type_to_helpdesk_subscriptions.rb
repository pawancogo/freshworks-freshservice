class AddTypeToHelpdeskSubscriptions < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql = "ALTER TABLE helpdesk_subscriptions ADD COLUMN share_type tinyint(2) unsigned NOT NULL DEFAULT 1,
    drop index index_helpdesk_subscriptions_on_account_id_ticket_id,
    drop index index_helpdesk_subscriptions_on_account_id_user_id,
    add index index_helpdesk_subscriptions_on_account_id_ticket_id_share_type(account_id, ticket_id, share_type),
    add index index_helpdesk_subscriptions_on_account_id_user_id_share_type(account_id, user_id, share_type)"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = "ALTER TABLE helpdesk_subscriptions DROP COLUMN share_type,
    drop index index_helpdesk_subscriptions_on_account_id_ticket_id_share_type,
    drop index index_helpdesk_subscriptions_on_account_id_user_id_share_type,
    add index index_helpdesk_subscriptions_on_account_id_ticket_id(account_id, ticket_id),
    add index index_helpdesk_subscriptions_on_account_id_user_id(account_id, user_id)"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end

