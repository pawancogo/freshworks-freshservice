class AddWorkspaceToBusinessRules < ActiveRecord::Migration[5.2]
   shard :none

  def self.up
    alter_table_sql = "ALTER TABLE `business_rules` ADD workspace_id int(11), DROP INDEX `index_business_rules_mapping_accid_modtype_name`, ADD UNIQUE KEY `index_business_rules_mapping_accid_wsid_modtype_name` (`account_id`,`workspace_id`,`module_type`,`name`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE business_rules drop workspace_id, DROP INDEX `index_business_rules_mapping_accid_wsid_modtype_name`, ADD UNIQUE KEY `index_business_rules_mapping_accid_modtype_name` (`account_id`,`module_type`,`name`);"
    MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
  end
end
