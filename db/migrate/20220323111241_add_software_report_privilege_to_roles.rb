class AddSoftwareReportPrivilegeToRoles < ActiveRecord::Migration[5.2]
  shard :none

  REPORTS_ROLES_HASH = { "Account Admin" => "ACCOUNT_ADMIN_REPORT_PRIVILEGES", "Admin" => "ADMINISTRATOR_REPORT_PRIVILEGES", "Configuration Manager"=> "CMDB_ADMIN_REPORT_PRIVILEGES", "SD Supervisor"=> "SUPERVISOR_REPORT_PRIVILEGES", "Release Manager"=> "RELEASE_MANAGER_REPORT_PRIVILEGES" }.freeze

  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each do |account|
        account.roles.where('default_role = true AND name in (?)', REPORTS_ROLES_HASH.keys).each do |role|
          report_privilege_data = Helpdesk::Roles.const_get(REPORTS_ROLES_HASH[role.name])
          role.report_privileges = Role.reports_mask(report_privilege_data)
          role.update_columns(report_privileges: role.report_privileges)
        end
        Rails.logger.info "Migrated software reports privileges for Account: #{account.id}"
      end
      puts "****completed for shard: #{shard}****"
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each do |account|
        account.roles.where('default_role = true AND name in (?)', REPORTS_ROLES_HASH.keys).each do |role|
          report_privilege_data = Helpdesk::Roles.const_get(REPORTS_ROLES_HASH[role.name]) - [:analytics_view_software, :analytics_edit_software, :analytics_manage_software]
          role.report_privileges = Role.reports_mask(report_privilege_data)
          role.update_columns(report_privileges: role.report_privileges)
        end
        Rails.logger.info "Migrated software reports privileges for Account: #{account.id}"
      end
      puts "****completed for shard: #{shard}****"
    end
  end
end
