# frozen_string_literal: true

require 'middleware/karafka/configuration'

# Application consumer from which all Karafka consumers should inherit
# You can rename it if it would conflict with your current code base (in case you're integrating
# Karafka with other frameworks)
class ApplicationConsumer < Karafka::BaseConsumer
  # Consumes the messages received from Kafka topic.
  # Iterates over the messages and checks account state of each message and passes the message with required attributes to be processed in the respective consumer classes.
  # Marks the message as consumed once processing is completed.
  def consume
    # Messages contain a batch of payloads that are polled from the Kafka broker.
    # Number of messages polled per batch can be configured in karafka.rb
    messages.each do |msg|
      run_middlewares(msg) do
        process_message(msg)
      end
    rescue => err
      Rails.logger.error("Karafka application_consumer error - Exception: #{err.message}")
      log_and_mark_error_message(msg) if retrying? && attempt >= max_retries
      raise err
    ensure
      Middleware::Karafka::ThreadData.clear_thread_local_data
    end
  end

  private

  attr_reader :message, :data, :payload

  # Runs the Karafka server middlewares in sequence.
  #
  # @param message [Karafka::Messages::Message] The incoming message from the Kafka topic.
  # @param block [Proc] block parameter representing the processing logic.
  #
  def run_middlewares(message, &block)
    Middleware::Karafka::Configuration.server_middlewares.reverse.inject(block) do |memo, middleware|
      -> { middleware.new(message).call(&memo) }
    end.call
  end

  # @private: Consumes the messages one by one.
  #
  # This method should be overridden in a subclass to provide the specific
  # implementation of consume message.
  #
  # Examples
  #
  #   class CustomClass
  #     def consume_message
  #       # Implement your custom logic to consume messages.
  #     end
  #   end
  #
  #   custom_object = CustomClass.new
  #   puts custom_object.consume_message
  #
  # Raises:
  # - NotImplementedError: This exception is raised when the method is not
  #   overridden in a subclass.
  #
  def consume_message
    raise NotImplementedError
  end

  # @private: Returns the allowed payload types.
  #
  # This method should be overridden in a subclass to provide the specific
  # implementation of allowed payload types. The overridden method should return
  # an array of allowed payload types.
  #
  # Examples
  #
  #   class CustomClass
  #     def allowed_payload_types
  #       ["ticket_update", "ticket_destroy"]
  #     end
  #   end
  #
  #   custom_object = CustomClass.new
  #   puts custom_object.allowed_payload_types
  #   # Output: ["ticket_update", "ticket_destroy"]
  #
  # Raises:
  # - NotImplementedError: This exception is raised when the method is not
  #   overridden in a subclass.
  #
  # @return [Array<String>] Allowed payload types
  def allowed_payload_types
    raise NotImplementedError
  end

  def process_message(msg)
    Rails.logger.info("Retry attempt #{attempt} of message in topic: #{msg.topic}, partition: #{msg.partition}, offset: #{msg.offset}") if retrying?
    @data = msg.payload['data']
    @payload = data['payload']
    @event = data['payload_type']
    consume_message
    mark_as_consumed(msg)
  end

  def log_and_mark_error_message(msg)
    Rails.logger.error("Error message marked as consumed - topic: #{msg.topic}, partition: #{msg.partition}, offset: #{msg.offset}")
    coordinator.pause_tracker.reset
    mark_as_consumed(msg)
  end

  def max_retries
    topic.dead_letter_queue ? topic.dead_letter_queue.max_retries : 0
  end
end
