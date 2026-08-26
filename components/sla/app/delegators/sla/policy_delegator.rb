# frozen_string_literal: true
module Sla
  class PolicyDelegator < ::BaseDelegator

    validates :name, required: true
    validates :conditions, required: true, unless: :is_default

    validate :policies_limit, on: :create
    validate :name_uniqueness
    validate :escalation_data
    validate :default_turn_off, on: :update

    def initialize(record, options)
      @scoper = options[:scoper]
      @mod = options[:parent_entity]
      super(record)
    end

    def policies_limit
      errors.add(:base, I18n.t('activerecord.errors.models.sla_policy.max_limit_reached',  module_type: I18n.t("modules.#{@mod}") )) if @scoper.count >= PolicyConstants::MAX_SLAS_PER_MODULE
    end

    def name_uniqueness
      errors.add(:name, I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: name.strip)) if @scoper.where.not(id: id).exists?(name: name.strip)
    end

    def escalation_data
      is_valid = true
      (escalations[:resolution] || {}).each do |level, escalation|
        errors.add(:escalations, I18n.t('activerecord.errors.models.sla_policy.invalid_escalation_level')) and break unless Helpdesk::SlaPolicy::ESCALATION_LEVELS_OPTIONS.include?(level.to_i)
        is_valid = valid_agent_ids?(escalation['agents_id']) && valid_agent_group_ids?(escalation['ag_list'])
        break unless is_valid
      end
      errors.add(:escalations, I18n.t('activerecord.errors.models.sla_policy.invalid_agents_or_groups')) unless is_valid && errors[:escalations].blank?
    end

    def valid_agent_ids?(agent_ids)
      return true if agent_ids.blank? # handles nil case too.
      ids_to_validate = agent_ids - BaseLevelAgreement::USER_PLACE_HOLDER.values
      return true if ids_to_validate.empty?
      (ids_to_validate - current_account.agents_details_from_cache.map(&:id)).empty?
    end

    def valid_agent_group_ids?(agent_group_ids)
      return true if agent_group_ids.blank?
      (agent_group_ids - current_account.groups_from_cache.map(&:id)).empty?
    end

    def default_turn_off
      errors.add(:active, I18n.t('activerecord.errors.models.sla_policy.default_turn_off')) if is_default && !active
    end

    def current_account
      @current_account ||= Account.current
    end
  end
end
