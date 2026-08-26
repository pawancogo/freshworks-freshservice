# frozen_string_literal: true
class ExplorePlan::TrialSubscription < ApplicationRecord
  include ExplorePlanHelper::TrialSubscription

  self.primary_key = :id

  belongs_to_account
  belongs_to :actor, class_name: :User

  after_update  :remove_enqueued_job, if: -> { saved_change_to_ends_at? || saved_change_to_status? }

  TRIAL_STATUSES = { active: 1, inactive: 2, cancelled: 3 }.freeze
  TRIAL_PERIOD_LENGTH = 21
  TRIAL_INTERVAL_IN_DAYS = 90
  TRIAL_EXPIRY_REMINDER_LENGTH = 16
  RESULTS = { upgraded: 1, downgraded: 2, addons_changed: 3 }.freeze
  VALIDATION_TYPE = {waiting_period: 1}


  validates :actor, presence: true
  validates :status, inclusion: TRIAL_STATUSES.values
  validates :from_plan, presence: true
  validates :trial_plan, presence: true

  def activate_trial
    ActiveRecord::Base.transaction do
      self.from_plan = account.subscription_from_cache.subscription_plan_id
      self.actor = User.current
      self.status = TRIAL_STATUSES[:active]
      self.ends_at = Time.now.end_of_day.utc + TRIAL_PERIOD_LENGTH.days
      trial_features_to_add
      save
    end
  end

  def update_trial(status)
    trial_features_to_drop
    self.status = status
    self.ends_at = Time.now.utc
    save
  end

  def extend_trial(days_count)
    days_count = days_count.to_i
    return errors.add(:base, t("invalid_days_provided")) if days_count < 0
    self.ends_at = ends_at + days_count.days
    save!
    enqueue_trial_expiry_request(ends_at)
  rescue StandardError => e
    Rails.logger.error "Exception while extending higher plan trial, acc: #{Account.current.id}"
    raise e
  end

  def active?
    status == TRIAL_STATUSES[:active]
  end

  def cancelled?
    status == TRIAL_STATUSES[:cancelled]
  end

  def days_left_until_next_trial
    return 0 if active?
    interval = TRIAL_INTERVAL_IN_DAYS - (Time.now.utc.to_datetime - ends_at.to_datetime).to_i
    (interval < 0) ? 0 : interval
  end


  def skip_validation(type)
    VALIDATION_TYPE[type] == skip_validation_type
  end
  
  def update_try_higher_plan(features_updated)
    features_updated ? update_trial_subscription_result : update_trial(TRIAL_STATUSES[:inactive])
  end

  private

  def trial_features_to_add
    existing_addons = account.subscription.addons
    Saas::SubscriptionActions.new.change_plan(account, account.subscription, existing_addons, { new_subscription: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.invert[trial_plan] })
  end

  def plan_downgraded?(old_subscription_id, new_subscription_id)
    return old_subscription_id > new_subscription_id
  end

  def trial_features_to_drop
    trial_subscription = account.active_trial_subscription
    existing_addons = account.subscription.addons
    trial_plan_name = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.invert[trial_subscription.trial_plan]
    Saas::SubscriptionActions.new.rollback_trial_plan(account, trial_plan_name, existing_addons, { new_subscription: account.subscription.plan_name.downcase.to_sym })
  end

  def remove_enqueued_job
    args = {method: 'deque_job'.freeze, id: Account.current.id , partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: Account.current.id , to_invoke: 'rollback_upgraded_trial_subscription'} }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    args = {method: 'deque_job'.freeze, id: Account.current.id , partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: Account.current.id , to_invoke: 'trial_subscription_expiry_reminder'} }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
  end

  # rubocop:disable Metrics/AbcSize, MCop/CopDisableFinder
  def update_trial_subscription_result
    old_subscription_id = from_plan
    new_subscription_id = Account.current.subscription.plan_id
    if old_subscription_id != new_subscription_id
      self.result_plan = new_subscription_id
      self.status = ExplorePlan::TrialSubscription::TRIAL_STATUSES[:inactive]
      self.result = plan_downgraded?(old_subscription_id, new_subscription_id) ? RESULTS[:downgraded] : RESULTS[:upgraded]
      self.ends_at = Time.now.utc
    else
      self.result = RESULTS[:addons_changed]
    end
    save!
  rescue StandardError => e
    NewRelic::Agent.notice_error(e, description: "Trial subscriptions : #{Account.current.id} :
          Error during subscription change or addon change")
    Rails.logger.error "Trial subscriptions : #{Account.current.id} : Error during subscription change or addon change : #{e.inspect} #{e.backtrace.join("\n\t")}"
  end
end
