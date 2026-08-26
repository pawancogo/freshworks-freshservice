# frozen_string_literal: true

module Csat
  class ChannelWorker < BaseWorker
    sidekiq_options queue: :survey_sync, retry: 1

    def perform(args)
      set_current_user(args)
      ChannelService.call(action: args[:action], params: args[:params])
    end
  end
end
