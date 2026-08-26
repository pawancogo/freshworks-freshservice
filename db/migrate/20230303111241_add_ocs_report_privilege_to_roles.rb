class AddOcsReportPrivilegeToRoles < ActiveRecord::Migration[5.2]
    shard :none
  
    REPORTS_ROLES_HASH = { "Account Admin" => "ACCOUNT_ADMIN_ESM_REPORT_PRIVILEGES", "Workspace Admin" => "WORKSPACE_ADMIN_REPORT_PRIVILEGES"}.freeze
    def self.up
      Sharding.run_on_all_shards do |shard|
        AccountIterator.each(joins: :subscription) do |account|
          reports_role_hash = REPORTS_ROLES_HASH
          account.roles.where('default_role = true AND name in (?)', reports_role_hash.keys).each do |role|
            report_privilege_data = Helpdesk::Roles.const_get(reports_role_hash[role.name])
            role.report_privileges = Role.reports_mask(report_privilege_data)
            role.update_columns(report_privileges: role.report_privileges)
          end
          Rails.logger.info "Migrated OCS reports privileges for Account: #{account.id}"
        end
        puts "****completed for shard: #{shard}****"
      end
    end
  
    def self.down
      Sharding.run_on_all_shards do |shard|
        AccountIterator.each do |account|
          reports_role_hash = REPORTS_ROLES_HASH
          account.roles.where('default_role = true AND name in (?)', reports_role_hash.keys).each do |role|
            report_privilege_data = Helpdesk::Roles.const_get(reports_role_hash[role.name]) - [:analytics_view_oncall, :analytics_edit_oncall, :analytics_manage_oncall]
            role.report_privileges = Role.reports_mask(report_privilege_data)
            role.update_columns(report_privileges: role.report_privileges)
          end
          Rails.logger.info "Migrated OCS reports privileges for Account: #{account.id}"
        end
        puts "****completed for shard: #{shard}****"
      end
    end
  end
  