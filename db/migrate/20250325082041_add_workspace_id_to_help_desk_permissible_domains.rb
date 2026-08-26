class AddWorkspaceIdToHelpDeskPermissibleDomains < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    sql = "ALTER TABLE helpdesk_permissible_domains
           ADD COLUMN workspace_id int(11),
           ADD INDEX index_helpdesk_permissible_domains_on_accid_wkspId_domain (account_id, workspace_id, domain);"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = "ALTER TABLE helpdesk_permissible_domains
           drop column workspace_id,
           DROP INDEX index_helpdesk_permissible_domains_on_accid_wkspId_domain;"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
