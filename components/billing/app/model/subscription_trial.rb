# frozen_string_literal: true
class SubscriptionTrial < ApplicationRecord
  include Trial::Helper::SubscriptionsHelper
  self.primary_key = :id

  belongs_to_account

  validates :entity_id, :entity_type, :status, :ends_at, presence: true

  after_commit :dequeue_rollback_subscription_trials, on: :update, if: -> { saved_change_to_ends_at? && (saved_change_to_status? && cancelled?) }

  after_update :enqueue_trial_cancelled_notification, if: -> { saved_change_to_status? && cancelled? }
  after_update :dequeue_rollback_subscription_trials, :dequeue_trial_expiry_reminder_notification, if: -> { saved_change_to_ends_at? && active? }
  after_commit :enqueue_rollback_subscription_trials, :enqueue_trial_activated_notification, :enqueue_trial_expiry_reminder_notification, on: :create

  scope :filter_by_trial_addons, -> { where(entity_type: Trial::Constants::ENTITY_TYPE[:trial_addon]) }
  scope :active_trial_addons, -> { where('entity_type = ? and status = ?', Trial::Constants::ENTITY_TYPE[:trial_addon], Trial::Constants::TRIAL_STATUSES[:active]) }
  scope :expired_trial_addons, -> { where('entity_type = ? and status = ?', Trial::Constants::ENTITY_TYPE[:trial_addon], Trial::Constants::TRIAL_STATUSES[:expired]) }

  def create_trial(entity_id, entity_type)
    self.entity_id = entity_id
    self.entity_type = entity_type
    self.status = Trial::Constants::TRIAL_STATUSES[:active]
    self.ends_at = Time.now.end_of_day.utc + Trial::Constants::TRIAL_PERIOD_LENGTH.days
    save!
  end

  def update_trial(status, ends_at = Time.now.utc)
    update(ends_at: ends_at, status: status)
  end

  def active?
    status == Trial::Constants::TRIAL_STATUSES[:active]
  end

  def cancelled?
    status == Trial::Constants::TRIAL_STATUSES[:cancelled]
  end

  def expired?
    status == Trial::Constants::TRIAL_STATUSES[:expired]
  end

  def days_left_till_trial_end
    active? ? (ends_at.utc.to_date - Time.now.utc.to_date).to_i : 0
  end

  private

  def dequeue_rollback_subscription_trials
    args = { method: 'deque_job'.freeze, id: account.id, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: account.id, entity_id: entity_id, to_invoke: 'rollback_subscription_trials'} }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
  end

  def enqueue_trial_activated_notification
    args = { email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:activated], entity_id: entity_id }
    SidekiqWorker.enqueue(Trial::AddonNotificationWorker, args)
  end

  def enqueue_trial_cancelled_notification
    entity_id = SubscriptionTrial.find_by(previous_changes.slice('ends_at', 'status'))&.entity_id
    args = {email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:cancelled], entity_id: entity_id, buisness_agent_ids: full_time_business_agents_ids}
    SidekiqWorker.enqueue(Trial::AddonNotificationWorker, args)
  end
end
