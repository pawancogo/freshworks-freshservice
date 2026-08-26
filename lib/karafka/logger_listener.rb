# :nocov:
# frozen_string_literal: true

module Karafka
  # Class to perform custom logic based on certain events happening during the lifecycle of consumption.
  class LoggerListener < Karafka::Instrumentation::LoggerListener
    # This method prints the structured logs when any error occurs and calls super so that Karafka framework can handle the error and log it in the respective environment's log file.
    # @param event [Karafka::Core::Monitoring::Event] event details including payload
    def on_error_occurred(event)
      ::Karafka::StructuredLogger.log(pass: 0) if event[:type].to_s == 'consumer.consume.error'
      Rails.logger.error("Karafka - Error occurred when processing event - type: #{event[:type]}, part: #{Current::Karafka.partition}, off: #{Current::Karafka.offset}, pType: #{Current::Karafka.payload_type}")
      NewRelic::Agent.notice_error(event[:error], { layer: :karafka, error_type: event[:type], partition: Current::Karafka.partition, offset: Current::Karafka.offset })
      super
    end

    def on_connection_listener_fetch_loop_received(event)
      messages_buffer = event[:messages_buffer]
      messages_buffer.each do |topic, partition, messages|
        messages.each do |msg|
          payload = msg.payload
          FsLogger.consumed_events("a_id=#{payload.dig('data', 'account_id')}, pType=#{payload.dig('data', 'payload_type')}, topic=#{topic}, part=#{partition}, off=#{msg.offset}")
        end
      end
    end

    # This method is invoked when each worker of a consumer stacks to process a batch of messages.
    # Sets the job ID of the job that's currently processing. This job ID is used to log in Karafka's stuctured logs.
    # Calls super to log the worker processing details and perform other handling defined in Karafka's framework.
    # @param event [Karafka::Core::Monitoring::Event] event details including payload
    def on_worker_process(event)
      Current::Karafka.job_id = event[:job].id
      super
    end

    # Clears everything stored in RequestStore to ensure that the previous job's ID is not logged during the next job's processing.
    # Extra safety to prevent thread leak.
    # Calls super to log the worker processing completion details and perform other handling defined in Karafka's framework.
    # @param event [Karafka::Core::Monitoring::Event] event details including payload
    def on_worker_processed(event)
      RequestStore.clear!
      super
    end
  end
end
