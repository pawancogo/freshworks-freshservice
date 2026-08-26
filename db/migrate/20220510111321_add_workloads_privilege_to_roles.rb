# frozen_string_literal: true

class AddWorkloadsPrivilegeToRoles < ActiveRecord::Migration[5.2]
  shard :none

  ROLES = { 'Account Admin': [:manage_group_members_workload, :manage_project_members_workload],
            'Admin': [:manage_group_members_workload, :manage_project_members_workload],
            'Problem Manager': [:manage_group_members_workload],
            'Change Manager': [:manage_group_members_workload],
            'Release Manager': [:manage_group_members_workload],
            'Project Manager': [:manage_project_members_workload],
            'SD Supervisor': [:manage_group_members_workload] 
          }.freeze

  def self.up
    AccountIterator.each(joins: :subscription) do |account|
      ROLES.each do |name, privilege|
        role = account.roles.find_by(default_role: true, name: name)
        role.privilege_list = role.abilities | privilege
        role.save!
        Rails.logger.info "WLM priv default role addition to Account: #{account.id}, Role id: #{role.id}, Privileges: #{role.privileges}, Report Privileges: #{role.report_privileges}"
      end
      Rails.logger.info "Migrated workload privileges for Account: #{account.id}"
    end
  end

  def self.down
    AccountIterator.each(joins: :subscription) do |account|
      ROLES.each do |name, privilege|
        role = account.roles.find_by(default_role: true, name: name)
        role.privilege_list = role.abilities - privilege
        role.save!
        Rails.logger.info "WLM priv default role removed to Account: #{account.id}, Role id: #{role.id}, Privileges: #{role.privileges}, Report Privileges: #{role.report_privileges}"
      end
      Rails.logger.info "Removed workload privileges for Account: #{account.id}"
    end
  end
end
