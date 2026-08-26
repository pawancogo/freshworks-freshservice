# frozen_string_literal: true

class ModifyIndexInAgentGroups < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    modify_index = 'ALTER TABLE agent_groups DROP INDEX index_agent_groups_on_account_id_and_user_id_and_group_id_unique,
    ADD INDEX index_agent_groups_on_account_id_user_id_group_id (`account_id`, `user_id`, `group_id`),
    ADD UNIQUE INDEX index_agent_groups_on_account_id_ws_id_user_id_group_id (`account_id`, `workspace_id`, `user_id`, `group_id`);'
    MigrationTemplates.execute!('alter_table', sql: modify_index)
  end

  def self.down
    modify_index = 'ALTER TABLE agent_groups DROP INDEX index_agent_groups_on_account_id_ws_id_user_id_group_id,
    DROP INDEX index_agent_groups_on_account_id_user_id_group_id,
    ADD UNIQUE INDEX index_agent_groups_on_account_id_and_user_id_and_group_id_unique (`account_id`, `user_id`, `group_id`);'
    MigrationTemplates.execute!('alter_table', sql: modify_index)
  end
end
