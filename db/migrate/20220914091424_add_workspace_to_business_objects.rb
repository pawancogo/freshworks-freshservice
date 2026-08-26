class AddWorkspaceToBusinessObjects < ActiveRecord::Migration[5.2]
   shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_business_objects ADD workspace_id int(11), ADD UNIQUE KEY `index_itil_business_object_on_accid_wsid_title` (`account_id`,`workspace_id`,`title`), DROP INDEX `index_itil_business_object_on_acc_id_title`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_business_objects drop workspace_id, ADD UNIQUE KEY `index_itil_business_object_on_acc_id_title` (`account_id`,`title`), DROP INDEX `index_itil_business_object_on_accid_wsid_title`;"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end