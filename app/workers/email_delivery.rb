# frozen_string_literal: true
require 'sidekiq/performable'

class EmailDelivery < BaseWorker

  sidekiq_options queue: :deliver_emails, retry: 10

  sidekiq_retries_exhausted do |msg, excep|
  	sidekiq_retry_handler(msg, excep)
  end

  def perform(args)
    Psych.load(args[:performable]).perform
  end

  private

    def self.sidekiq_retry_handler(msg, excep)
      Rails.logger.tagged(msg["jid"]) { Rails.logger.info "Retries exhausted: #{excep.message} - #{msg.inspect}" }
      super
    end
end
