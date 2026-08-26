# frozen_string_literal: true
class AddTaskSequencingPrivilegesToRoles < ActiveRecord::Migration[4.2]
  shard :all
  NON_ESM_ROLES = ['Account Admin', 'Admin']
  IT_SUPERVISOR_ROLE = 'IT Supervisor'
  COMMON_PRIVILEGES = [:reorder_ticket_tasks, :edit_ticket_tasks_dependency, :manage_change_tasks, :reorder_change_tasks, :edit_change_tasks_dependency, :manage_problem_tasks, :reorder_problem_tasks, :edit_problem_tasks_dependency, :manage_release_tasks, :reorder_release_tasks, :edit_release_tasks_dependency]
  ROLE_SPECIFIC_PRIVILEGES = {
    'Change Manager' => [:manage_change_tasks, :reorder_change_tasks, :edit_change_tasks_dependency, :manage_problem_tasks, :manage_release_tasks],
    'Problem Manager' => [:manage_problem_tasks, :reorder_problem_tasks, :edit_problem_tasks_dependency, :manage_change_tasks],
    'Release Manager' => [:manage_release_tasks, :reorder_release_tasks, :edit_release_tasks_dependency, :manage_change_tasks],
    'IT Agent' => [:manage_change_tasks, :manage_problem_tasks, :manage_release_tasks],
    'SD Supervisor' => [:manage_problem_tasks],
    'SD Agent' => [:manage_change_tasks, :manage_problem_tasks],
    'Business Team Supervisor' => [:reorder_ticket_tasks, :edit_ticket_tasks_dependency],
    'Project Manager' => [:manage_change_tasks, :manage_problem_tasks]
  }
  class <<  self
    def up
      Sharding.run_on_all_shards do
        AccountIterator.each do |account|
          roles = account.roles
          roles.each do |role|
            if default_role?(account, role)
              if common_privilege_role?(account, role)
                role.privilege_list = role.abilities | COMMON_PRIVILEGES
              elsif ROLE_SPECIFIC_PRIVILEGES.key?(role.name)
                role.privilege_list = role.abilities | ROLE_SPECIFIC_PRIVILEGES[role.name]
              end
              role.save!
            end
            if custom_role?(role)
              role.privilege_list = role.abilities.concat(privileges_for_custom_role(role)).uniq
              role.save!
            end
          end
          Rails.logger.info "Migrated task sequencing privileges for Account: #{account.id}"
        end
      end
    end

    def down
      Sharding.run_on_all_shards do
        AccountIterator.each do |account|
          roles = account.roles
          roles.each do |role|
            role.privilege_list = role.abilities.reject! { |ability| ability.in?(COMMON_PRIVILEGES) }
            role.save!
          end
          Rails.logger.info "Removed task sequencing privileges for Account: #{account.id}"
        end
      end
    end

    def default_role?(account, role)
      role.default_role && (common_privilege_role?(account, role) || ROLE_SPECIFIC_PRIVILEGES.key?(role.name))
    end

    def common_privilege_role?(account, role)
      (!account.esm_enhancements_enabled? && NON_ESM_ROLES.include?(role.name)) || (IT_SUPERVISOR_ROLE == role.name)
    end

    def custom_role?(role)
      !role.default_role && (role.abilities.include?(:view_changes) || role.abilities.include?(:view_problems) || role.abilities.include?(:view_releases))
    end

    def privileges_for_custom_role(role)
      privilege_list = []
      privilege_list << :manage_change_tasks if role.abilities.include?(:view_changes)
      privilege_list << :manage_problem_tasks if role.abilities.include?(:view_problems)
      privilege_list << :manage_release_tasks if role.abilities.include?(:view_releases)
      privilege_list
    end
  end
end
