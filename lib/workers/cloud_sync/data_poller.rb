# frozen_string_literal: true
module Workers
  module CloudSync
    class DataPoller < BaseWorker
      sidekiq_options queue: :cloud_sync_data_poller
      include Workers::CloudSync::Poller

      def perform(args)
        register_poller(jid)

        poller_result = handle_messages
        write_poller_stats(poller_result)
      rescue => e
        Rails.logger.error(
          "class=cloud_user_sync_data_poller, method=perform, error_message=Failed while polling queue, " \
          "exception_message=#{e.message}, exception_backtrace=#{e.backtrace.take(20)}"
        )
      ensure
        deregister_poller(jid)
      end

      private

      # Core polling and message handling
      def handle_messages
        Rails.logger.info "Workers::Cloud_Sync::DataPoller has been triggered"
        cloud_queue.bulk_poll(message_attribute_names: META_ATTRIBUTES_LIST) do |_message, message_attributes|
          process_message(message_attributes)
        end
      end

      # Process a single message
      def process_message(message_attributes)
        s3_path = message_attributes.dig('S3_FILE_PATH', :string_value)
        return if s3_path.blank?

        message = read_s3_payload(s3_path)

        log_message_metadata(message)

        dispatch_worker(message, s3_path)
      rescue => e
        Rails.logger.error(
          "class=marketplace_app_discovery_data_poller, method=process_message, sqs_message_attributes=#{message_attributes}, " \
          "message=Failed while processing SQS message, exception_message=#{e.message}, " \
          "exception_backtrace=#{e.backtrace.take(20)}"
        )
      end

      # Dispatch the correct Sidekiq worker based on category/sub_category
      def dispatch_worker(message, s3_path)
        Rails.logger.info "Workers::CloudSync::DataPoller ::::::::: dispatch_worker initiated"
        Rails.logger.info "Workers::CloudSync::DataPoller ::::::::: dispatch_worker
        message::::category:::#{message.dig(:metadata, :category)&.downcase}
        ::::sub_category:::#{message.dig(:metadata, :sub_category)&.downcase}"
        category      = message.dig(:metadata, :category)&.downcase
        sub_category  = message.dig(:metadata, :sub_category)&.downcase

        worker_class_name = Workers::CloudSync::Constants::WORKER_DISPATCH_MAP.dig(category, sub_category)
        return unless worker_class_name

        SidekiqWorker.enqueue(
          worker_class_name.constantize,
          account_id: message[:metadata][:account_id],
          msg_path: s3_path
        )
      end

      # Read and parse the payload from S3
      def read_s3_payload(s3_path)
        raw_data = CloudAdapter::Storage.read(s3_path, S3_CONFIG[:temp_bucket])
        JSON.parse(raw_data).deep_symbolize_keys!
      end

      # Log trace details for visibility
      def log_message_metadata(message)
        trace_id   = message.dig(:metadata, :trace_id)
        account_id = message.dig(:metadata, :account_id)

        Rails.logger.info(
          "class=cloud_sync_data_poller, method=handle_messages, trace_id=#{trace_id}, account_id=#{account_id}"
        )
      end

      # Write poller stats to logs
      def write_poller_stats(poller_result)
        stats = {
          request_count: poller_result.request_count,
          received_message_count: poller_result.received_message_count,
          last_message_received_at: poller_result.last_message_received_at,
          polling_started_at: poller_result.polling_started_at,
          polling_stopped_at: poller_result.polling_stopped_at
        }

        FsLogger.discovery("id:#{jid}, ver:0, acc:0, type:Cloud_Sync, os_type:0, error_code:0, data:#{stats.to_json}")
      end

      # Returns the cloud queue for polling
      def cloud_queue
        CloudAdapter::Sqs.new(queue_name: SQS[:cloud_sync_queue])
      end
    end
  end
end
