# frozen_string_literal: true

module Policy
  class PolicyDelegator < ::BaseDelegator
    attr_accessor :scoper, :action, :module_type, :policy_type, :max_policies, :exclude_ids

    validate :name_uniqueness, if: -> { %i[create update draft_create draft_update publish].include?(action.to_sym) }
    validate :policy_limit, if: -> { %i[create draft_create].include?(action.to_sym) && max_policies.present? }

    def initialize(record, options)
      @scoper = options[:scoper]
      @action = options[:action]
      @module_type = options[:module_type]
      @policy_type = options[:policy_type]
      @max_policies = options[:max_policies]
      @exclude_ids = Array(options[:exclude_ids])
      super(record)
    end

    def policy_limit
      return if scoper.not_deleted.standalone.count < max_policies

      errors.add(:base, I18n.t(:'maximum_limit_msg', mod: 'policies'))
    end

    def name_uniqueness
      return if name.blank?

      excluded = [id] + exclude_ids
      exists = scoper.not_deleted
                     .where.not(id: excluded)
                     .exists?(name: name.strip, module_type: module_type, policy_type: policy_type)
      errors.add(:name, I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: name.strip)) if exists
    end
  end
end
