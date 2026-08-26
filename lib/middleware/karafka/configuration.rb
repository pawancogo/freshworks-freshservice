# frozen_string_literal: true

require 'middleware/karafka/thread_data'
require 'middleware/karafka/logging'
require 'middleware/karafka/multitenancy'
require 'middleware/karafka/approval_epoch_validator'
module Middleware
  module Karafka
    # Defines set of configurable attributes for `Karafka`
    # During application's initialization, these can be configured
    # @example Karafka configuration
    #   Karafka::Configuration.configure do |config|
    #     config.server_middlewares = []
    #     config.uuid_extractor = -> (message) { message['uniq_id'] } # We can provide any field from the message payload.
    #   end
    module Configuration
      extend self
      mattr_accessor :uuid_extractor, default: ->(data) { data.dig('data', 'payload', 'uuid') }

      def configure
        yield self
        validate_server_middlewares!
      end

      def server_middlewares
        @server_middlewares ||= begin
          [
            Middleware::Karafka::ThreadData,
            Middleware::Karafka::Logging,
            Middleware::Karafka::Multitenancy,
            Middleware::Karafka::ApprovalEpochValidator
          ]
        end
      end

      private

      def validate_server_middlewares!
        raise ArgumentError, 'must be an array' unless server_middlewares.is_a?(Array)
      end
    end
  end
end
