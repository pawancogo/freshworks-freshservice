# frozen_string_literal: true

class ExplorePlan::RollbackUpgradedTrialSubscription
  include Itil::SubscriptionsHelper

  def initialize
    @account = Account.current
  end

  def initiate_rollback
    update_trial_subscription
    Account.current.conv_analytics_feature_sync
    send_trial_expired_notification
  end

  private

  def current_account
    @account = Account.current
  end

  def trial_subscription
    @trial_subscription ||= @account.trial_subscriptions.find_by(status: ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active])
  end

  def update_trial_subscription
    trial_subscription.update_trial(ExplorePlan::TrialSubscription::TRIAL_STATUSES[:inactive])
  end

  def send_trial_expired_notification
    trial_sub = SubscriptionPlan.find(trial_subscription.trial_plan)
    features_lost, _addons_features_lost = get_diff_features(trial_sub, Account.current.subscription, true)
    SubscriptionNotifier.trial_subscription_notify(@account, features_lost, false, :trial_expired).deliver_custom
    SubscriptionNotifier.trial_subscription_notify(@account, nil, true, :trial_expired ).deliver_custom
  end
end
