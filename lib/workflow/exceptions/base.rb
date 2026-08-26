# frozen_string_literal: true
# :nocov:
module Workflow
  module Exceptions
    module Base
      class BaseError < StandardError
        attr_reader :status_code, :message, :details

        def initialize(message = self.class.name.split("::").last, details: {})
          @status_code = details[:response_code] || 500
          @message = message
          @details = details
          super(message)
        end
      end

      class BadRequestError < BaseError; end
      class UnauthorizedError < BaseError; end
      class ForbiddenError < BaseError; end
      class NotFoundError < BaseError; end
      class TemporaryServerError < BaseError; end
      class RateLimitError < BaseError; end
      class UnexpectedError < BaseError; end
      class ConnectionError < BaseError; end
      class TimeoutError < BaseError; end

      class ExceptionHandler
        ERROR_MAP = {
          400 => BadRequestError,
          401 => UnauthorizedError,
          403 => ForbiddenError,
          404 => NotFoundError,
          408 => TimeoutError,
          429 => RateLimitError,
          500 => TemporaryServerError,
          502 => TemporaryServerError,
          503 => TemporaryServerError,
          504 => TemporaryServerError
        }.freeze
        private_constant :ERROR_MAP

        def handle_failure(result)
          error_class =
          if result.timed_out?
            TimeoutError
          elsif result.code.zero?
            ConnectionError
          else
            ERROR_MAP[result.status_code] || UnexpectedError
          end

          raise error_class.new(result.response[:message], details: { response_code: result.status_code })
        end
      end
    end
  end
end
# :nocov:
