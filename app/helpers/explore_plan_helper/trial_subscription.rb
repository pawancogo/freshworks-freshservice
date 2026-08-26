# frozen_string_literal: true
module ExplorePlanHelper
  module TrialSubscription
  AGENT_SUBJECT_TEMPLATE = {
    trial_activated: {
      template: 'trial_subscription_activated',
      subject: -> _trial_plan { I18n.t('explore_plan.trial_subscription.activated_modal.email.agent.subject') }
    },
    trial_expired: {
      template: 'trial_subscription_expired',
      subject: -> trial_plan { I18n.t('explore_plan.trial_subscription.expired_modal.email.agent.subject', trial_plan: trial_plan ) }
    },
    trial_expiring: {
      template: 'trial_subscription_expiry_reminder',
      subject: -> trial_plan { I18n.t('explore_plan.trial_subscription.expiring_reminder_modal.email.agent.subject', trial_plan: trial_plan) }
    },
    trial_cancelled: {
      template: 'trial_subscription_cancelled',
      subject: -> trial_plan { I18n.t('explore_plan.trial_subscription.cancelled_modal.email.agent.subject', trial_plan: trial_plan) }
    }
  }

  SUPPORT_SUBJECT_TEMPLATE = {
    trial_activated: {
      template: 'support_trial_subscription_activated',
      subject: -> { I18n.t('explore_plan.trial_subscription.activated_modal.email.support.subject', id: Account.current.id, domain: Account.current.full_domain) }
    },
    trial_expired: {
      template: 'support_trial_subscription_expired',
      subject: -> { I18n.t('explore_plan.trial_subscription.expired_modal.email.support.subject', id: Account.current.id, domain: Account.current.full_domain) }
    },
    trial_expiring: {
      template: 'support_trial_subscription_expiry_reminder',
      subject: -> { I18n.t('explore_plan.trial_subscription.expiring_reminder_modal.email.support.subject', id: Account.current.id, domain: Account.current.full_domain) }
    }
  }

  TRIAL_EXPIRY_DAYS = 7
  BANNER_INDEX_VALUE = [15, 16, 17, 18]

  def plan_name(plan_id)
    SubscriptionPlan::SUBSCRIPTION_PLAN_IDS[plan_id]
  end

  def explore_plan_banner_details
    trial_subscription = Account.current.trial_subscriptions.last
    return if trial_subscription.blank?
    trial_subscription.active? ? active_trial_subscription_banner(trial_subscription) : cancel_trial_subscription_banner(trial_subscription)
  end

  # rubocop:disable Metrics/AbcSize, MCop/CopDisableFinder
  def active_trial_subscription_banner(active_subscription)
    created_at = active_subscription.created_at.utc.to_date
    ends_at = active_subscription.ends_at.utc.to_date
    # banner expires after 7days
    return I18n.t('explore_plan.explore_plan_banner.active_trial_day1', higher_plan_name: plan_name(active_subscription.trial_plan)), BANNER_INDEX_VALUE[0] if expiry_calculation(created_at)
    # expires on the same day
    return I18n.t('explore_plan.explore_plan_banner.active_trial_day16', higher_plan_name: plan_name(active_subscription.trial_plan)), BANNER_INDEX_VALUE[1] if (created_at + ExplorePlan::TrialSubscription::TRIAL_EXPIRY_REMINDER_LENGTH) == Time.current.utc.to_date
    # expires on the same day
    return I18n.t('explore_plan.explore_plan_banner.active_trial_day21', higher_plan_name: plan_name(active_subscription.trial_plan), original_plan_name: plan_name(active_subscription.from_plan)), BANNER_INDEX_VALUE[2] if ends_at == Time.current.utc.to_date
  end
  # rubocop:enable Metrics/AbcSize, MCop/CopDisableFinder

  def expiry_calculation(timestamp)
    current_date = Time.current.utc.to_date
    range = timestamp + TRIAL_EXPIRY_DAYS
    current_date.between?(timestamp, range)
  end

  def cancel_trial_subscription_banner(cancelled_subscription)
    # banner expires after 7days
    return unless cancelled_subscription.cancelled? && expiry_calculation(cancelled_subscription.ends_at.utc.to_date)
    return I18n.t('explore_plan.explore_plan_banner.customer_cancels_trial', higher_plan_name: plan_name(cancelled_subscription.trial_plan), original_plan_name: plan_name(cancelled_subscription.from_plan)), BANNER_INDEX_VALUE[3]
  end

  def enqueue_trial_expiry_request(scheduled_time)
    args = {method: 'enque_job'.freeze, id: Account.current.id , scheduled_time: scheduled_time.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: Account.current.id , to_invoke: 'rollback_upgraded_trial_subscription'} }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
  end
  end
end
