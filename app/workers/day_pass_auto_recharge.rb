# frozen_string_literal: true

class DayPassAutoRecharge < BaseWorker
  sidekiq_options queue: :random_jobs, retry: 3

  def perform(args)
    day_pass_config = DayPassConfig.find(args[:id])
    day_pass_config.try_auto_recharge
  end
end
