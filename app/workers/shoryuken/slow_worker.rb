# frozen_string_literal: true

module Shoryuken
  class SlowWorker < Shoryuken::GlobalWorker
    shoryuken_options queue: 'sidekiq_job_backup_slow'
  end
end
