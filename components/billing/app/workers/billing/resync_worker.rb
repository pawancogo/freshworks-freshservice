# frozen_string_literal: true
class Billing::ResyncWorker < BaseWorker
  sidekiq_options queue: :billing_resync

  def perform(args)
    account = Account.current
    return if account.subscription.state == Billing::Constants::SUSPENDED
    User.current = account.all_users.where(user_role: 1).first
    Billing::Handler::Entities::Executor.new(params: args.deep_symbolize_keys).call
  end
end
