# frozen_string_literal: true

class ItamInjectAdmBsmPrivileges < ActiveRecord::Migration[6.1]
  shard :none

  ADM_BSM_VIEW_ONLY = %i[
    view_adm_bsm_ag
    view_adm_bsm_bs
  ].freeze

  ADM_BSM_VIEW_EDIT = %i[
    view_adm_bsm_ag
    edit_adm_bsm_ag
    view_adm_bsm_bs
    edit_adm_bsm_bs
  ].freeze

  ADM_BSM_FULL_CRUD = %i[
    view_adm_bsm_ag
    create_adm_bsm_ag
    edit_adm_bsm_ag
    delete_adm_bsm_ag
    view_adm_bsm_bs
    create_adm_bsm_bs
    edit_adm_bsm_bs
    delete_adm_bsm_bs
  ].freeze

  ALL_ADM_BSM_PRIVILEGES = ADM_BSM_FULL_CRUD

  ROLE_PRIVILEGE_MAP = {
    'Configuration Manager'  => ADM_BSM_FULL_CRUD,
    'IT Supervisor'          => ADM_BSM_FULL_CRUD,
    'IT Ops Agent'           => ADM_BSM_VIEW_EDIT,
    'IT Agent'               => ADM_BSM_VIEW_ONLY,
    'Problem Manager'        => ADM_BSM_VIEW_ONLY,
    'Change Manager'         => ADM_BSM_VIEW_ONLY,
    'Release Manager'        => ADM_BSM_VIEW_ONLY,
    'Contract Manager'       => ADM_BSM_VIEW_ONLY,
    'Project Manager'        => ADM_BSM_VIEW_ONLY,
    'Project Member'         => ADM_BSM_VIEW_ONLY,
    'Procurement Manager'    => ADM_BSM_VIEW_ONLY
  }.freeze

  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        inject_adm_bsm_privileges(account)
      end
      Rails.logger.info("[ItamInjectAdmBsmPrivileges] Completed up for shard: #{shard}")
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each(joins: :subscription) do |account|
        remove_adm_bsm_privileges(account)
      end
      Rails.logger.info("[ItamInjectAdmBsmPrivileges] Completed down for shard: #{shard}")
    end
  end

  def self.inject_adm_bsm_privileges(account)
    account.roles.each do |role|
      target_privileges = resolve_privileges_for(role)
      next unless target_privileges

      updated_privileges = role.abilities | target_privileges
      next if updated_privileges == role.abilities

      Rails.logger.info("[ItamInjectAdmBsmPrivileges] Account #{account.id} — Before save role '#{role.name}' (id=#{role.id}): #{role.inspect}")

      role.privileges = Role.privileges_mask(updated_privileges).to_s
      role.modules_scope = Role.get_scopes(updated_privileges)

      begin
        role.save!
        Rails.logger.info("[ItamInjectAdmBsmPrivileges] Account #{account.id} — After save role '#{role.name}' (id=#{role.id}): #{role.inspect} added #{(target_privileges - role.abilities).inspect}")
      rescue => e
        Rails.logger.error("[ItamInjectAdmBsmPrivileges] Account #{account.id} — error saving role #{role.id}: #{e.message}")
      end
    end
  end

  def self.remove_adm_bsm_privileges(account)
    account.roles.each do |role|
      updated_privileges = role.abilities - ALL_ADM_BSM_PRIVILEGES
      next if updated_privileges == role.abilities

      Rails.logger.info("[ItamInjectAdmBsmPrivileges] Account #{account.id} — Before save role '#{role.name}' (id=#{role.id}): #{role.inspect}")

      role.privileges = Role.privileges_mask(updated_privileges).to_s
      role.modules_scope = Role.get_scopes(updated_privileges)

      begin
        role.save!
        Rails.logger.info("[ItamInjectAdmBsmPrivileges] Account #{account.id} — After save role '#{role.name}' (id=#{role.id}): #{role.inspect} removed #{(role.abilities - updated_privileges).inspect}")
      rescue => e
        Rails.logger.error("[ItamInjectAdmBsmPrivileges] Account #{account.id} — error saving role #{role.id}: #{e.message}")
      end
    end
  end

  def self.resolve_privileges_for(role)
    return ROLE_PRIVILEGE_MAP[role.name] if role.default? && ROLE_PRIVILEGE_MAP.key?(role.name)

    return nil unless role.abilities.include?(:view_ci)

    if role.abilities.include?(:manage_ci) && role.abilities.include?(:delete_ci)
      ADM_BSM_FULL_CRUD
    elsif role.abilities.include?(:manage_ci)
      ADM_BSM_VIEW_EDIT
    else
      ADM_BSM_VIEW_ONLY
    end
  end
end
