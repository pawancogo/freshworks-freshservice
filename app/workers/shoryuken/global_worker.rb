# frozen_string_literal: true

module Shoryuken
  class GlobalWorker
    class ReadFromS3Error < StandardError; end
    class ErrorWithNoRetry < StandardError; end

    include Shoryuken::Worker

    shoryuken_options queue: 'sidekiq_job_backup', auto_delete: true, retry_intervals: [10.seconds, 30.seconds, 1.minute]

    def perform(_sqs_msg, data)
      begin
        sidekiq_data = JSON.parse data
        sidekiq_data['args'][0] = read_from_s3(sidekiq_data['payload_id']) if sidekiq_data['payload_id']
        params = sidekiq_data['args'].first
        params.symbolize_keys! rescue params
        Kernel.const_get(sidekiq_data['class']).new().perform(params)
      rescue ReadFromS3Error
        raise
      rescue => ex
        raise if sidekiq_data['retry'].to_i > 0

        Rails.logger.info "Error while performing worker in shoryuken: \n#{ex.message}\n#{ex.backtrace.join("\n")}"
        push_to_dlq(sidekiq_data, ex)
        raise ErrorWithNoRetry
      end
    end

    def read_from_s3(payload_id)
      begin
        JSON.parse(CloudAdapter::Storage.read(payload_id, S3_CONFIG[:sidekiq_payload]))
      rescue
        raise ReadFromS3Error.new("Error in reading sidekiq payload with payload_id: #{payload_id}")
      end
    end

    def push_to_dlq(msg, exception)
      exceptions_to_rescue = BG_JOBS_CONFIG['sidekiq']['remove_list'].map { |exception_name| Object.const_get(exception_name) }
      return if exceptions_to_rescue.include?(exception.class)

      Rails.logger.info "Pushing job to DLQ with no retry - jid: #{msg['jid']}"
      $sidekiq_backup_dlq.send_message(message_body: msg)
    end
  end
end
