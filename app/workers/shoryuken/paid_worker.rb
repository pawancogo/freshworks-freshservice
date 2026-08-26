# frozen_string_literal: true

module Shoryuken
  class PaidWorker < Shoryuken::GlobalWorker
    shoryuken_options queue: 'sidekiq_job_backup_paid'
  end
end
