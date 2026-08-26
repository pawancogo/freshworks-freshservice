# frozen_string_literal: true
module Interstellar
  class CustomEventsWorker < BaseWorker
    sidekiq_options queue: :integrationbg_Worker

    def perform(args)
      Interstellar::Integration.new.push_custom_events_data(args)
    end
  end
end
