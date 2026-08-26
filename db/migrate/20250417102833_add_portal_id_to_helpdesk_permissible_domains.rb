class AddPortalIdToHelpdeskPermissibleDomains < ActiveRecord::Migration[6.1]
  shard :none
  
  def self.up
    sql = "ALTER TABLE helpdesk_permissible_domains
           ADD COLUMN portal_id int(11),
           ADD INDEX index_helpdesk_permissible_domains_on_accid_portalId_domain (account_id, portal_id, domain);"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end

  def self.down
    sql = "ALTER TABLE helpdesk_permissible_domains
           drop column portal_id,
           DROP INDEX index_helpdesk_permissible_domains_on_accid_portalId_domain;"
    MigrationTemplates.execute!('alter_table', sql: sql)
  end
end
