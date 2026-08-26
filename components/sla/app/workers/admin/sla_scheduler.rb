class Admin::SlaScheduler < Admin::JobScheduler

  sidekiq_options queue: :sla_scheduler

  SLA_TASKS = {
      trial: {
        queue_name: :trial_sla, class_name: Admin::TrialSlaWorker
      },
      paid: {
        queue_name: :sla, class_name: Admin::SlaWorker
      },
      free: {
        queue_name: :free_sla, class_name: Admin::FreeSlaWorker
    }
  }.deep_freeze

  private

  def populate_account_iterator_options(options)
    options[:joins], options[:conditions] = populate_joins_and_conditions
  end

  def worker_args
    { module_type: module_type }
  end

  def populate_joins_and_conditions
    case module_type
    when :ticket
      [[:subscription], "Ubx::Constants::#{subscription_type.to_s.upcase}_ACCOUNTS_CONDITION".constantize]
    when :change
      [[:subscription, :features], " #{"Ubx::Constants::#{subscription_type.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' "]
    when :problem
      [[:subscription, :features], " #{"Ubx::Constants::#{subscription_type.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' "]
    else
      []
    end
  end

  def module_type
    @module_type ||= (args[:module_type]&.to_sym || :ticket)
  end

  def condition?(account)
    case module_type
    when :ticket then true
    when :change then account.change_sla_policy_enabled?
    when :problem then account.problem_sla_policy_enabled?
    else false
    end
  end

  def tasks
    SLA_TASKS
  end

  def job_type
    :sla
  end
end
