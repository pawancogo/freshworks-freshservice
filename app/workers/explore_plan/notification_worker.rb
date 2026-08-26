# frozen_string_literal: true
class ExplorePlan::NotificationWorker < BaseWorker
  include Itil::SubscriptionsHelper

  sidekiq_options queue: :explore_plan, retry: 1

  def perform(args)
    send_notification(args)
  end

  def send_notification(args)
    send_notification_to_admins(args[:action])
    send_notification_to_support(args[:action]) if args[:is_support]
  end

  private

  def current_account
    @account = Account.current
  end

  def send_notification_to_admins(action)
    SubscriptionNotifier.trial_subscription_notify(Account.current, diff_features, false, action.to_sym ).deliver_custom
  end

  def send_notification_to_support(action)
    SubscriptionNotifier.trial_subscription_notify(Account.current, nil, true, action.to_sym ).deliver_custom
  end

  def diff_features
    trial_subscription = Account.current.latest_trial_subscription
    return if trial_subscription.nil?
    trial_sub = SubscriptionPlan.find(trial_subscription.trial_plan)
    features_lost, _addons_features_lost = get_diff_features(trial_sub, Account.current.subscription, true)
    return features_lost
  end
end
