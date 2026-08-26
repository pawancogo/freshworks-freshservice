# frozen_string_literal: true
class WebhookJobsTrigger < BaseWorker
  sidekiq_options queue: :schedule_in_kairos
  # Reusing schedule_in_kairos queue as the load would be minimal in this queue
  # A new queue would unnecessary increase the load on redis

  # rubocop:disable Metrics/AbcSize
  def perform(args)
    begin
      webhook_queue = CloudAdapter::Sqs.new(queue_name: SQS[:webhook_jobs])
      webhook_queue.bulk_poll do |throttler_args|
        begin
          throttler_args.deep_symbolize_keys!
          SidekiqWorker.enqueue(Throttler, throttler_args)
        rescue => processing_excep
          NewRelic::Agent.notice_error(processing_excep)
          Rails.logger.error("WebhookJobsTrigger: Error: Failed while processing message - #{processing_excep.message} at #{processing_excep.backtrace.first} and retry_count is #{throttler_args.dig(:args, :retry_count)}")
        end
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("WebhookJobsTrigger: Error: Failed while polling queue - #{e.message} at #{e.backtrace.first} and retry_count is #{throttler_args.dig(:args, :retry_count)}")
    end
  end
  # rubocop:enable Metrics/AbcSize
end
