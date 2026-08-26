class Admin::OlaScheduler < Admin::JobScheduler

  sidekiq_options queue: :ola_scheduler

  OLA_TASKS = {
    trial: {
      account_method: :trial_accounts, queue_name: :trial_ola, class_name: Admin::TrialOlaWorker
    },
    paid: {
      account_method: :paid_accounts, queue_name: :ola, class_name: Admin::OlaWorker
    },
    free: {
      account_method: :free_accounts, queue_name: :free_ola, class_name: Admin::FreeOlaWorker
    }
  }.deep_freeze

  private

  def populate_account_iterator_options(options)
    options[:joins] = [:subscription]
    options[:conditions] = "Ubx::Constants::#{subscription_type.to_s.upcase}_ACCOUNTS_CONDITION".constantize
  end

  def tasks
    OLA_TASKS
  end

  def job_type
    :ola
  end
end
