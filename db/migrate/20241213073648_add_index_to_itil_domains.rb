class AddIndexToItilDomains < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    alter_table_sql = "ALTER TABLE itil_domains
    ADD INDEX index_itil_domains_on_account_id_department_id_domain_source (`account_id`, `department_id`, `domain_source`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end

  def self.down
    alter_table_sql = "ALTER TABLE itil_domains
    DROP INDEX index_itil_domains_on_account_id_department_id_domain_source (`account_id`, `department_id`, `domain_source`);"
    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
end
