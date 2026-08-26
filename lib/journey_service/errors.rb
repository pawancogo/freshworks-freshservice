# frozen_string_literal: true
module JourneyService
  module Errors
    class RequestTimedOutException < StandardError
    end

    class BadRequestException < StandardError
    end

    class AuthorizationException < StandardError
    end

    class NotFoundException < StandardError
    end

    class VersionConflictException < StandardError
    end

    class IndexRejectedException < StandardError
    end

    class InternalServerException < BadRequestException
    end

    class ServiceUnavailableException < BadRequestException
    end

    class DefaultException < StandardError
    end
  end
end
