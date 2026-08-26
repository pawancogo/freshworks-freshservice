# frozen_string_literal: true

module Middleware
  module Karafka
    # Middleware class responsible for setting & resetting current variables within the Karafka gem framework.
    class ThreadData
      def initialize(message)
        @message = message
      end

      # Middleware method to set thread-local data, execute the block, and ensure clearing of thread-local data afterwards.
      def call(&block)
        User.reset_current
        write_thread_local_data
        block.call
      end

      # Clears all thread-local data.
      # Job ID needs to persist in the thread until the current batch of messages is processed.
      # Invoked after every message processing, re-assigns the current job's ID to the Current thread variables.
      # Job ID is cleared in `Karafka::LoggerListener#on_worker_processed`.
      def self.clear_thread_local_data
        job_id = Current::Karafka.job_id
        RequestStore.clear!
        Current::Karafka.job_id = job_id
        Account.reset_current
        User.reset_current
        Thread.current[:message_uuid] = nil
      end

      private

      attr_reader :message

      # Sets message-related data in `Current::Karafka` for logging purposes.
      def write_thread_local_data
        Current::Karafka.start_time = Time.now.utc
        Current::Karafka.offset = message.metadata.offset
        Current::Karafka.partition = message.metadata.partition
        Current::Karafka.uuid = extract_uuid(Karafka::Configuration.uuid_extractor, message.payload)
        Current::Karafka.payload_type = message.payload.dig('data', 'payload_type')
        Current::Karafka.traceparent = message.headers['traceparent']
        Thread.current[:message_uuid] = Current::Karafka.uuid
      end

      # Extracts UUID from data using the provided path (Proc or String)
      def extract_uuid(uuid_extractor, data)
        uuid_extractor.call(data)
      end
    end
  end
end
