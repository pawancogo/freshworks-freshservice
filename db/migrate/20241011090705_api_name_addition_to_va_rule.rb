class ApiNameAdditionToVaRule < ActiveRecord::Migration[6.1]
  shard :none
  def self.up
    begin
      alter_table_sql = "ALTER TABLE va_rules ADD COLUMN api_name varchar(255),
        ADD COLUMN created_by bigint(20), ADD COLUMN updated_by bigint(20),
        ADD unique index index_va_rules_on_acc_id_rule_type_workspace_id_api_name(account_id, rule_type, workspace_id, api_name);"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      Rails.logger.error "Exception in adding column to va_rules table: #{e.message}"
    end
  end

  def self.down
    begin
      alter_table_sql = "ALTER TABLE va_rules DROP COLUMN api_name,
        DROP COLUMN created_by, DROP COLUMN updated_by,
        DROP index index_va_rules_on_acc_id_rule_type_workspace_id_api_name;"
      MigrationTemplates.execute!("alter_table", sql: alter_table_sql)
    rescue => e
      Rails.logger.error "Exception in dropping column from va_rules table: #{e.message}"
    end
  end
end
