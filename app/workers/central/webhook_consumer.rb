# frozen_string_literal: true
module Central
  class WebhookConsumer < BaseWorker
    sidekiq_options queue: :random_jobs, retry: 5

    attr_accessor :params, :bundle_id

    def perform(args)
      @params = args[:payload]
      safe_send(args[:type])
    end

    private

    def account_created_event_callback
      Freshchat::CallbackProcessor.new(params: { domain: params.dig('payload', 'account', 'domain'),
                                                 bundle_id: params.dig('payload', 'account', 'bundle_identifier'),
                                                 unified_url: params.dig('payload', 'account', 'unified_url'),
                                                 alias_name: params.dig('payload', 'account', 'alias') }).create
    end

    def bulk_record_export_operation_completed_event_callback
      Archival::CallbackProcessor.new(params.deep_symbolize_keys).perform
    end

    def wallstreet_metering_consumption_alert_event_event_callback
      ServiceBot::CallbackProcessor.new(params: params.deep_symbolize_keys).call
    end
  end
end
