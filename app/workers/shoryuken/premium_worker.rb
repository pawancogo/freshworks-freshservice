# frozen_string_literal: true

module Shoryuken
  class PremiumWorker < Shoryuken::GlobalWorker
    shoryuken_options queue: 'sidekiq_job_backup_premium'
  end
end
