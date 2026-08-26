module Admin
  class TrialSlaWorker < Admin::SlaWorker
    sidekiq_options queue: :trial_sla
  end
end