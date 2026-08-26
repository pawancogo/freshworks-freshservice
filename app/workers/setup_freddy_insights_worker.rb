# frozen_string_literal: true
class SetupFreddyInsightsWorker < BaseWorker
  sidekiq_options queue: :to_fresh_pipe_ubx, retry: 3

  def perform(args = {})
    SetupFreddyInsights.new.call
  end
end
