# frozen_string_literal: true

module MarketplaceAppSeeding
  class AmazonConnectWorker < BaseWorker
    include Marketplace::TicketSourceSeed
    sidekiq_options queue: :random_jobs, retry: 1

    SOURCE_NAME = 'Amazon Connect'.freeze

    def perform(args)
      begin
        seed_ticket_source(SOURCE_NAME)
      rescue => ex
        Rails.logger.info "Unable to create amazon connect source :: #{ex.message}"
      end
    end
  end
end
