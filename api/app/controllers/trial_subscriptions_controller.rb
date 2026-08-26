# frozen_string_literal: true
class TrialSubscriptionsController < ApiApplicationController
  include ExplorePlanHelper::TrialSubscription

  skip_before_action :build_object, only: [:cancel]
  before_action :check_feature, :sanitize_params

  def create
    if @item.activate_trial
      Account.current.clear_account_features_cache
      enqueue_trial_expiry_request(@item.ends_at)
      send_trial_activated_notification
      enqueue_trial_expiry_reminder_notification
      head :no_content
    else
      render_custom_errors
    end
  end

  def cancel
    if @item.update_trial(ExplorePlan::TrialSubscription::TRIAL_STATUSES[:cancelled])
      Account.current.clear_account_features_cache
      send_trial_cancelled_notification
      head :no_content
    else
      render_custom_errors(@item)
    end
  end

  private

  def load_object(items = scoper)
    @item = current_account.trial_subscriptions.find_by(status: ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active])
    log_and_render_404 unless @item
  end

  def scoper
    ExplorePlan::TrialSubscription
  end

  def validate_params
    params[cname].permit(:trial_plan)
    trial_subscription_validation = TrialSubscriptionsValidation.new(params[cname], string_request_params?)
    render_errors(trial_subscription_validation.errors, trial_subscription_validation.error_options) and return unless trial_subscription_validation.valid?(action)
  end

  def sanitize_params
    action = params[:action].to_sym
    trial_subscription_delegator = TrialSubscriptionsDelegator.new(@item, action)
    render_errors(trial_subscription_delegator.errors, trial_subscription_delegator.error_options) unless trial_subscription_delegator.valid?
  end

  def send_trial_activated_notification
    args = {is_support: true, action: 'trial_activated'}
    SidekiqWorker.enqueue(ExplorePlan::NotificationWorker, args)
  end

  def send_trial_cancelled_notification
    args = {is_support: false, action: 'trial_cancelled'}
    SidekiqWorker.enqueue(ExplorePlan::NotificationWorker, args)
  end

  def enqueue_trial_expiry_reminder_notification
    scheduled_time = ExplorePlan::TrialSubscription:: TRIAL_EXPIRY_REMINDER_LENGTH.days.from_now
    args = {method: 'enque_job'.freeze, id: current_account.id , scheduled_time: scheduled_time.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: current_account.id, action_name: 'trial_expiring', to_invoke: 'trial_subscription_expiry_reminder'} }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
  end

  def check_feature
    return if current_account.try_higher_plan_enabled?
    render_base_error(:explore_plan_not_supported, :forbidden)
  end
end
