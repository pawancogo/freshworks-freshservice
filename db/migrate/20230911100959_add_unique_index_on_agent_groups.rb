# frozen_string_literal: true
class AddUniqueIndexOnAgentGroups < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    alter_table_sql = "ALTER TABLE agent_groups
    ADD UNIQUE INDEX index_agent_groups_on_account_id_and_user_id_and_group_id_unique (`account_id`, `user_id`, `group_id`),
    DROP INDEX index_agent_groups_on_account_id_and_user_id_and_group_id;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE agent_groups
    ADD INDEX index_agent_groups_on_account_id_and_user_id_and_group_id (`account_id`, `user_id`, `group_id`),
    DROP INDEX index_agent_groups_on_account_id_and_user_id_and_group_id_unique;"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
