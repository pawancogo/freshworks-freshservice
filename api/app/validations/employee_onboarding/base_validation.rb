# frozen_string_literal: true
class EmployeeOnboarding::BaseValidation < ApiValidation
  attr_reader :action, :active, :agent, :requester

  validates :active, data_type: { rules: 'Boolean', ignore_string: :allow_string_param , required: true}, if: :toggle?
  validates :agent, data_type: { rules: Array}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: :initiator_groups?
  validates :requester, data_type: { rules: Array}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: :initiator_groups?
  validate  :agent_group, :requester_group, if: :initiator_groups?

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

  def initiator_groups?
    ['initiator_groups'].include?(action)
   end

  def toggle?
    ['toggle'].include?(action)
  end

  def current_account
    @account ||= Account.current
  end
end
