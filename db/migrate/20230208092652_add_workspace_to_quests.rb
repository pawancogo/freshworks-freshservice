class AddWorkspaceToQuests < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE quests ADD workspace_id int(11) DEFAULT 2, ADD KEY `index_quests_on_account_id_and_category_and_ws` (`account_id`, `category`, `workspace_id`), DROP INDEX `index_quests_on_account_id_and_category`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE quests drop workspace_id, ADD KEY `index_quests_on_account_id_and_category` (`account_id`, `category`), DROP INDEX `index_quests_on_account_id_and_category_and_ws`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end

