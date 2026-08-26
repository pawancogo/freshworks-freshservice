# frozen_string_literal: true
class BusinessCalendarPolicyDelegator < BaseDelegator

  validate :bh_policy_limit, on: :create
  validate :valid_business_calendar?
  validate :name_uniqueness

  def initialize(record, options)
    @scoper = options[:scoper]
    @bhp_max_count = options[:bhp_max_count] || @scoper.count
    super(record)
  end

  private

  def bh_policy_limit
    errors.add(:base, I18n.t('activerecord.errors.models.business_calendar_policy.max_limit_reached',  module_type: I18n.t("modules.#{module_type}") )) if @bhp_max_count >= BusinessCalendarPolicy::MAX_POLICIES
  end

  def name_uniqueness
    errors.add(:name, I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: name.strip)) if @scoper.where.not(id: id).exists?(name: name.strip)
  end

  def valid_business_calendar?
    errors.add(:business_calendar_id, I18n.t('activerecord.errors.models.business_calendar_policy.invalid_business_calendar_id')) if !business_calendar || business_calendar.deleted? || (business_calendar.workspace_id != workspace_id)
  end
end
