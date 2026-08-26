# frozen_string_literal: true

module Retryable
  # Wrapper for retrying a block of code
  # @param max_attempts [Integer] number of attempts until giving up
  # @param error_classes [Array<Class>] errors which require retries
  # @param error_log_params [Hash<Symbol>] params to be logged in case of retries or retry exhaustion
  # @param block [Proc] block of code to be executed with retries
  def self.execute(max_attempts: , error_classes: [Exception], error_log_params: {}, &block)
    attempts = 0
    begin
      block.call
    rescue *error_classes => e
      attempts += 1
      if attempts <= max_attempts
        Rails.logger.error(construct_error_message(e.message, attempts, error_log_params, max_attempts))
        retry
      else
        Rails.logger.error("Max retries reached for account #{Account.current.id} with the params #{error_log_params}")
        raise e
      end
    end
  end

  def self.construct_error_message(error, attempts, error_params, max_attempts)
    message = "An error occurred for account #{Account.current.id}"
    message = "#{message} on action with params #{error_params}" if error_params
    "#{message} for (attempt #{attempts}/#{max_attempts}): #{error}"
  end
end
