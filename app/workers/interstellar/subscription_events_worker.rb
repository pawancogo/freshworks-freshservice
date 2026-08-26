# frozen_string_literal: true
module Interstellar
  class SubscriptionEventsWorker < BaseWorker
    sidekiq_options queue: :integrationbg_Worker

    def perform(args)
      Interstellar::Integration.new(event: args[:event]).push_subscription_data
    end
  end
end
