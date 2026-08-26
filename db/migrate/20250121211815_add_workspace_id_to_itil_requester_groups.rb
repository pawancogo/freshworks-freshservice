# frozen_string_literal: true

class AddWorkspaceIdToItilRequesterGroups < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = "ALTER TABLE itil_requester_groups
    ADD COLUMN workspace_id INT DEFAULT 1,
    ADD UNIQUE INDEX index_itil_req_groups_on_acc_ws_name (`account_id`, `workspace_id`, `name`(80)),
    ADD UNIQUE INDEX index_itil_req_groups_on_acc_ws_api_name (`account_id`, `workspace_id`, `api_name`),
    DROP INDEX index_itil_req_groups_on_accid_apiname,
    DROP INDEX index_itil_req_groups_on_account_name;"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = "ALTER TABLE itil_requester_groups
    DROP INDEX index_itil_req_groups_on_acc_ws_name,
    DROP INDEX index_itil_req_groups_on_acc_ws_api_name,
    DROP COLUMN workspace_id,
    ADD UNIQUE INDEX index_itil_req_groups_on_accid_apiname (`account_id`, `api_name`),
    ADD UNIQUE INDEX index_itil_req_groups_on_account_name (`account_id`, `name`(80));"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
