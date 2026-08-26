class AddManageTeamDashboardPrivilegeToAdminRolesAndAgents < ActiveRecord::Migration[5.2]
  shard :none

  MTD_PRIVILEGE = [:manage_team_dashboards]

  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        if account.esm_enhancements_enabled?
          add_new_ability_to_default_admin_role(account)
          add_new_ability_to_custom_admin_role(account)
          Rails.logger.info "Migrated Team Dashboards Privilege for Account: #{account.id}"
        else
          Rails.logger.info "Skipping the migration as it's a non ESM Account: #{account.id}"
        end
      end
      Rails.logger.info "****Completed For Shard: #{shard}****"
    end
  end

  def self.add_new_ability_to_default_admin_role(account)
    default_admin_role_names = ['Account Admin', 'Admin', 'Workspace Admin']
    account.roles.where('default_role = true AND role_type = ? AND name in (?)', Role::ROLE_TYPES[:admin], default_admin_role_names).each do |role|
      unless role.safe_send(:has_ability?, :manage_team_dashboards, role.privileges.to_i) 
        role.privilege_list = role.abilities | MTD_PRIVILEGE
        role.save!
      else
        Rails.logger.info "Already has MTD ability for Account: #{account.id} and Role: #{role.id}"
      end
    end
  end

  def self.add_new_ability_to_custom_admin_role(account)
    account.roles.where('default_role = false AND role_type = ?', Role::ROLE_TYPES[:admin]).each do |role|
      if role.safe_send(:has_ability?, :manage_users, role.privileges.to_i) && !role.safe_send(:has_ability?, :manage_team_dashboards, role.privileges.to_i)
        role.privilege_list = role.abilities | MTD_PRIVILEGE
        role.save!
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        if account.esm_enhancements_enabled?
          remove_new_ability_to_default_admin_role(account)
          remove_new_ability_to_custom_admin_role(account)
          Rails.logger.info "Migrated Team Dashboards Privilege for Account: #{account.id}"
        else
          Rails.logger.info "Skipped the migration as not an ESM Account: #{account.id}"
        end
      end
      Rails.logger.info "****completed for shard: #{shard}****"
    end
  end

  def self.remove_new_ability_to_default_admin_role(account)
    default_admin_role_names = ['Account Admin', 'Admin', 'Workspace Admin']
    account.roles.where('default_role = true AND role_type = ? AND name in (?)', Role::ROLE_TYPES[:admin], default_admin_role_names).each do |role|
      if role.safe_send(:has_ability?, :manage_team_dashboards, role.privileges.to_i) 
        role.privilege_list = role.abilities - MTD_PRIVILEGE
        role.save!
      end
    end
  end

  def self.remove_new_ability_to_custom_admin_role(account)
    account.roles.where('default_role = false AND role_type = ?', Role::ROLE_TYPES[:admin]).each do |role|
      if role.safe_send(:has_ability?, :manage_team_dashboards, role.privileges.to_i) 
        role.privilege_list = role.abilities - MTD_PRIVILEGE
        role.save!
      end
    end
  end

end
