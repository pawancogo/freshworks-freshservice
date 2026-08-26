# frozen_string_literal: true
module Offboarding
  class InitiatorFormValidation < ApiValidation
    attr_reader :action, :initiator_form_active, :agent, :asset_form_active, :software_form_active, :asset_ticket_creation, :software_ticket_creation,
                :requester

    validates :initiator_form_active, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }, if: :update?
    validates :asset_form_active, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }, if: :update?
    validates :software_form_active, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }, if: :update?
    validates :asset_ticket_creation, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }, if: :update?
    validates :software_ticket_creation, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }, if: :update?
    validates :agent, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: :update?
    validates :requester, data_type: { rules: Array}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: :update?
    validate  :agent_group, :requester_group, if: :update?

    def initialize(base_params)
      super(base_params)
    end

    def agent_group
      return if agent.blank? or errors[:agent].any?
      result = current_account.groups_from_cache.select { |grp| agent.include?(grp.id) }.collect { |grp| grp.id }.compact
      errors.add(:agent, I18n.t('js_translations.employee_onboarding.errors.group_not_present')) if (agent - result).any?
    end

    def requester_group
      return if requester.blank? or errors[:requester].any?
      result = current_account.requester_groups.where(id: requester).ids
      errors.add(:requester, I18n.t('js_translations.employee_onboarding.errors.group_not_present')) if (requester - result).any?
    end

    private

    def update?
      ['update'].include?(action)
    end

    def current_account
      @account ||= Account.current
    end
  end
end
