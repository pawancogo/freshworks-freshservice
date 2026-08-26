# frozen_string_literal: true

module MarketplaceAppSeeding
  class ZoomPhoneWorker < BaseWorker
    include Marketplace::TicketSourceSeed
    sidekiq_options queue: :random_jobs, retry: 1

    SOURCE_NAME = 'Zoom Phone'.freeze

    def perform(args)
      begin
        seed_ticket_source(SOURCE_NAME)
      rescue => ex
        Rails.logger.info "Unable to create zoom phone source :: #{ex.message}"
      end
    end
  end
end
