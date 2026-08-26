# frozen_string_literal: true

class WorkloadManagementFeature < Features::Feature
  include PlanningFieldsHelperMethods

  validate :wlm_eligible?, on: :create
  after_commit :disable_wlm_config, on: :destroy

  private

  def disable_wlm_config
    wlm_config = ::Config.workload_management_config&.with_indifferent_access
    workload_settings_hash = wlm_config.present? ? wlm_config.merge({ enabled: false }) : { enabled: false }
    Account.current.configs.workload_management = workload_settings_hash.deep_symbolize_keys
  end

  def wlm_eligible?
    errors.add(:base, I18n.t('workload-management.errors.cannot_access_feature')) unless SubscriptionPlan::WLM_PLANS.key?(Account.current.subscription.subscription_plan_id)
  end
end
