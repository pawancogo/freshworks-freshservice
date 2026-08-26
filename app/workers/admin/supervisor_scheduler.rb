class Admin::SupervisorScheduler < Admin::JobScheduler

  sidekiq_options queue: :supervisor_scheduler

  SUPERVISOR_TASKS = {
    trial: {
      account_method: :trial_accounts, queue_name: :trial_supervisor,
      class_name: Admin::TrialSupervisorWorker
    },
    paid: {
      account_method: :paid_accounts, queue_name: :supervisor,
      class_name: Admin::SupervisorWorker
    },
    free: {
      account_method: :free_accounts, queue_name: :free_supervisor,
      class_name: Admin::FreeSupervisorWorker
    }
  }.deep_freeze

  private

  def populate_account_iterator_options(options)
    options[:joins] = [:subscription]
    options[:conditions] = "Ubx::Constants::#{subscription_type.to_s.upcase}_ACCOUNTS_CONDITION".constantize
    options[:select] << ', accounts.mode'
  end

    def tasks
      SUPERVISOR_TASKS
    end

    def condition?(account)
      account.supervisor_rules.count > 0
    end

    def ws_specific_enqueue?(account)
      true
    end

    def job_type
      :supervisor
    end

    def ws_scoper(account)
      WorkspaceStrategies::Helpers::SupervisorRules.fetch('ws_scoper', account)
    end
end
