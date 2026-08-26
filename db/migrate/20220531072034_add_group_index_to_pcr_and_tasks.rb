class AddGroupIndexToPcrAndTasks < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    alter_table_sql = 'CREATE index index_itil_tasks_on_account_id_group_id ON itil_tasks (`account_id`,`group_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    alter_table_sql = 'CREATE index index_itil_changes_on_account_id_group_id ON itil_changes (`account_id`,`group_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    alter_table_sql = 'CREATE index index_itil_problems_on_account_id_group_id ON itil_problems (`account_id`,`group_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    alter_table_sql = 'CREATE index index_itil_releases_on_account_id_group_id ON itil_releases (`account_id`,`group_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = 'DROP index index_itil_tasks_on_account_id_group_id ON itil_tasks (`account_id`,`group_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    alter_table_sql = 'DROP index index_itil_changes_on_account_id_group_id ON itil_changes (`account_id`,`group_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    alter_table_sql = 'DROP index index_itil_problems_on_account_id_group_id ON itil_problems (`account_id`,`group_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
    alter_table_sql = 'DROP index index_itil_releases_on_account_id_group_id ON itil_releases (`account_id`,`group_id`);'
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
