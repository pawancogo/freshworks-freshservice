# frozen_string_literal: true
class Billing::Events::SubscriptionCancellationScheduled < Billing::Events::Base
  include AccountCancelMethods

  def execute
    current_account.create_subscription_change_request(config_hash)
  end

  def post_process
    create_fd_churn_ticket(config_hash) if applicable_env? && !current_account.skip_subscription_schedule_email?
    subscription.non_renewing = true
    subscription.set_contract_end_date(content.dig(:subscription, :contract_term, :contract_end))
    subscription.sneaky_save_and_clear_cache
    current_account.remove_subscription_cancel_revertible_key
  end

  private

  def config_hash
    @config_hash ||= create_config_hash
  end

  def create_config_hash
    current_user = User.current
    config = {name: current_user.try(:name), email: current_user.try(:email)}
    config[:request_type] = SUBSCRIPTION_CANCELLATION
    config
  end
end
