module Admin
  class TrialOlaWorker < Admin::OlaWorker
    sidekiq_options queue: :trial_ola
  end
end