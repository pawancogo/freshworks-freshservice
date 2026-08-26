class AddParallelApprovalPrivilegesToRoles < ActiveRecord::Migration[6.1]
  shard :all

  ALL_PRIVILEGES = [:cancel_change_approvals, :edit_ticket_approval_groups, :edit_ticket_approval_chains, :edit_change_approval_groups, :edit_change_approval_chains]

  ROLE_SPECIFIC_PRIVILEGES = {
    'Account Admin' => [:cancel_ticket_approvals, :cancel_change_approvals, :edit_ticket_approval_groups, :edit_ticket_approval_chains, :edit_change_approval_groups, :edit_change_approval_chains],
    'Admin' => [:cancel_ticket_approvals, :cancel_change_approvals, :edit_ticket_approval_groups, :edit_ticket_approval_chains, :edit_change_approval_groups, :edit_change_approval_chains],
    'SD Supervisor' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains],
    'SD Agent' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains, :edit_change_approval_groups, :edit_change_approval_chains, :cancel_change_approvals],
    'Business Agent' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains],
    'Business Team Supervisor' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains],
    'IT Agent' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains, :edit_change_approval_groups, :edit_change_approval_chains, :cancel_change_approvals],
    'IT Supervisor' => [:cancel_change_approvals, :edit_ticket_approval_groups, :edit_ticket_approval_chains, :edit_change_approval_groups, :edit_change_approval_chains],
    'Change Manager' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains, :edit_change_approval_groups, :edit_change_approval_chains, :cancel_change_approvals],
    'Release Manager' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains, :edit_change_approval_groups, :edit_change_approval_chains, :cancel_change_approvals],
    'Configuration Manager' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains],
    'IT Ops Agent' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains, :edit_change_approval_groups, :edit_change_approval_chains, :cancel_change_approvals],
    'Project Manager' => [:edit_change_approval_groups, :edit_change_approval_chains, :cancel_change_approvals],
    'Procurement Manager' => [:edit_ticket_approval_groups, :edit_ticket_approval_chains, :cancel_change_approvals]
  }
  
  class <<  self
    def up
      Sharding.run_on_all_shards do
        AccountIterator.each do |account|
          roles = account.roles
          roles.each do |role|
            if default_role?(account, role)
              role.privilege_list = role.abilities | ROLE_SPECIFIC_PRIVILEGES[role.name]
              role.save!
            end
            if custom_role?(role)
              role.privilege_list = role.abilities.concat(privileges_for_custom_role(role))
              role.save!
            end
          end
          Rails.logger.info "Migrated parallel approval privileges for Account: #{account.id}"
        end
      end
    end

    def down
      Sharding.run_on_all_shards do
        AccountIterator.each do |account|
          roles = account.roles
          roles.each do |role|
            role.privilege_list = role.abilities - ALL_PRIVILEGES
            role.save!
          end
          Rails.logger.info "Removed parallel approval privileges for Account: #{account.id}"
        end
      end
    end

    def default_role?(account, role)
      role.default_role && ROLE_SPECIFIC_PRIVILEGES.key?(role.name)
    end

    def custom_role?(role)
      !role.default_role && (role.abilities.include?(:delete_changes) || role.abilities.include?(:edit_ticket_properties))
    end

    def privileges_for_custom_role(role)
      privilege_list = []
      privilege_list |= [:edit_change_approval_groups, :edit_change_approval_chains, :cancel_change_approvals] if role.abilities.include?(:delete_changes)
      privilege_list |= [:edit_ticket_approval_groups, :edit_ticket_approval_chains] if role.abilities.include?(:edit_ticket_properties)
      privilege_list
    end
  end
end
