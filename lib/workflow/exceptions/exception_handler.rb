# frozen_string_literal: true
# :nocov:
module Workflow
  module Exceptions
    class ExceptionHandler
      ERROR_MAP = {
        400 => :BadRequestError,
        401 => :UnauthorizedError,
        403 => :ForbiddenError,
        404 => :NotFoundError,
        408 => :TimeoutError,
        429 => :RateLimitError,
        500 => :TemporaryServerError,
        502 => :TemporaryServerError,
        503 => :TemporaryServerError,
        504 => :TemporaryServerError
      }.freeze
      private_constant :ERROR_MAP

      attr_reader :module_name

      def initialize(module_name)
        @module_name = module_name
      end

      def handle_api_failure(result)
        error_class =
        if result.timed_out?
          resolve_exception_class(:TimeoutError)
        elsif result.status_code.zero?
          resolve_exception_class(:ConnectionError)
        else
          resolve_exception_class(ERROR_MAP[result.status_code] || :UnexpectedError)
        end
        raise error_class.new(result.response[:message], details: { response_code: result.status_code })
      end

      def handle_grpc_failure(result)
        error_class = case result&.response&.dig(:code)
        when :gateway_timeout
          resolve_exception_class(:TimeoutError)
        when :service_unavailable
          resolve_exception_class(:ConnectionError)
        when :invalid_record
          resolve_exception_class(:NotFoundError)
        when :invalid_field
          resolve_exception_class(:BadRequestError)
        when :access_denied
          resolve_exception_class(:PermissionDeniedError)
        else
          resolve_exception_class(:UnexpectedError)
        end
        raise error_class.new(result.response[:message], details: { grpc_code: result.response[:code] })
      end

      private

      def resolve_exception_class(error_type)
        "Workflow::Exceptions::#{module_name}::#{error_type}".constantize
      rescue NameError
        "Workflow::Exceptions::#{module_name}::UnexpectedError".constantize
      end
    end
  end
end
# :nocov:
