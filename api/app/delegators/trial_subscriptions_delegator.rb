# frozen_string_literal: true
class TrialSubscriptionsDelegator < BaseDelegator
  attr_accessor :latest_trial_subscription, :trial_plan

  validate :trial_subscription_presence, if: -> { @action == :cancel }
  validate :trial_subscription_absence, :check_last_trial_subscription, :check_for_downgrade_trial, if: -> { @action == :create }

  def initialize(record, action)
    super(record)
    @action = action
    @latest_trial_subscription ||= Account.current.trial_subscriptions.last
    @trial_plan = record.trial_plan if record.present? && record.trial_plan.present?
  end

  def trial_subscription_absence
    return unless latest_trial_subscription.present? && latest_trial_subscription.active?
    errors.add(:trial_plan, :explore_plan_already_active)
  end

  def check_last_trial_subscription
    return if latest_trial_subscription.present? && !latest_trial_subscription.active? && latest_trial_subscription.skip_validation(:waiting_period)
    return unless latest_trial_subscription.present? && !latest_trial_subscription.active? && (latest_trial_subscription.days_left_until_next_trial > 0)
    errors.add(:trial_plan, :cannot_active_plan_before_waiting_period)
  end

  def check_for_downgrade_trial
    return unless Account.current.subscription_from_cache.subscription_plan_id >= trial_plan
    errors.add(:trial_plan, :explore_plan_downgrade_error, trial_plan: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS[trial_plan])
  end

  def trial_subscription_presence
    return unless latest_trial_subscription.present? && !latest_trial_subscription.active?
    errors.add(:trial_plan, :explore_plan_not_active)
  end
end
