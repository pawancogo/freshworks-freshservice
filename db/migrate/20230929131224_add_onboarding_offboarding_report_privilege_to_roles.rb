# Migration will run during GA . Need to run role wise migration to avoid race condition during role updation
class AddOnboardingOffboardingReportPrivilegeToRoles < ActiveRecord::Migration[5.2]
  shard :none

  REPORTS_ROLES_HASH = { "IT Supervisor" => "IT_SUPERVISOR_REPORT_PRIVILEGES", "Business Team Supervisor" => "BUSINESS_TEAM_SUPERVISOR_REPORT_PRIVILEGES"}.freeze
  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        reports_role_hash = REPORTS_ROLES_HASH
        account.roles.where('default_role = true AND name in (?)', reports_role_hash.keys).each do |role|
          report_privilege_data = Helpdesk::Roles.const_get(reports_role_hash[role.name])
          role.report_privileges = Role.reports_mask(report_privilege_data)
          role.save!
        end
        Rails.logger.info "Migrated Onboarding Offboarding reports privileges for Account: #{account.id}"
      end
      puts "****completed for shard: #{shard}****"
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each do |account|
        reports_role_hash = REPORTS_ROLES_HASH
        account.roles.where('default_role = true AND name in (?)', reports_role_hash.keys).each do |role|
          report_privilege_data = Helpdesk::Roles.const_get(reports_role_hash[role.name]) - [:analytics_view_onboarding_requests, :analytics_edit_onboarding_requests, :analytics_manage_onboarding_requests, :analytics_view_offboarding_requests, :analytics_edit_offboarding_requests, :analytics_manage_offboarding_requests]
          role.report_privileges = Role.reports_mask(report_privilege_data)
          role.save!
        end
        Rails.logger.info "Migrated Onboarding Offboarding reports privileges for Account: #{account.id}"
      end
      puts "****completed for shard: #{shard}****"
    end
  end
end
