module Admin
  class TrialSupervisorWorker < Admin::SupervisorWorker
    sidekiq_options queue: :trial_supervisor
  end
end