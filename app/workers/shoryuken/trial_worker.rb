# frozen_string_literal: true

module Shoryuken
  class TrialWorker < Shoryuken::GlobalWorker
    shoryuken_options queue: 'sidekiq_job_backup_trial'
  end
end
