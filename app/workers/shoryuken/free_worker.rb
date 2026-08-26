# frozen_string_literal: true

module Shoryuken
  class FreeWorker < Shoryuken::GlobalWorker
    shoryuken_options queue: 'sidekiq_job_backup_free'
  end
end
