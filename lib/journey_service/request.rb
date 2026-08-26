# frozen_string_literal: true
module JourneyService
  class Request
    attr_accessor :typhoeus_request, :additional_info, :logger, :response

    TIMEOUT = 55
    RETRY_COUNT = 5
    MAX_SLEEP = 10

    def initialize(path, method, uuid, headers, payload, additional_info = {}, body = {})
      @logger = JourneyService::Logger.new(uuid)
      @additional_info = additional_info || {}
      @retry_attempts = 0
      circuit.run do
        # For POST requests, send payload as JSON body instead of query params
        if body.present?
          @typhoeus_request = Typhoeus::Request.new(
            path,
            method: method,
            body: body.to_json,
            headers: headers.merge('content-type' => 'application/json'),
            accept_encoding: 'gzip, deflate',
            timeout: @additional_info.fetch(:timeout) { TIMEOUT }
          )
        else
          @typhoeus_request = Typhoeus::Request.new(
            path,
            method: method,
            params: payload,
            headers: headers,
            accept_encoding: 'gzip, deflate',
            timeout: @additional_info.fetch(:timeout) { TIMEOUT }
          )
        end
        attach_callbacks
        @typhoeus_request.run
      end
    end

    def attach_callbacks
      @typhoeus_request.on_failure { |response| handle_response(response) }
      @typhoeus_request.on_success { |response| handle_response(response) }
    end

    def handle_response(response)
      @response = Response.new(response)
      log_details(@typhoeus_request)
      return if @response.code.to_s.start_with?('2')
      if @response.code.to_s.start_with?('5') && @retry_attempts < RETRY_COUNT
        @retry_attempts += 1
        @typhoeus_request.run
      elsif @response.code.to_s == '429' && @retry_attempts < RETRY_COUNT
        @retry_attempts += 1
        # Exponential backoff: 2s, 4s, 8s, 16s
        sleep_time = [2**@retry_attempts, MAX_SLEEP].min
        sleep(sleep_time)
        @typhoeus_request.run
      else
        handle_failure
      end
    end

    def handle_failure
      NewRelic::Agent.notice_error(Errors::RequestTimedOutException.new('Response timed out while invoking the journey service')) if @response.timed_out?
      error_class = case @response.code
        when 400 then Errors::BadRequestException
        when 401 then Errors::AuthorizationException
        when 404 then Errors::NotFoundException
        when 409 then Errors::VersionConflictException
        when 429 then Errors::IndexRejectedException
        when 500 then Errors::InternalServerException
        when 503, 504 then Errors::ServiceUnavailableException
        else Errors::DefaultException
      end
      NewRelic::Agent.notice_error(error_class.new("#{error_class} raised while invoking the journey service"))
    end

    def log_details(request)
      logger.log_info(request, @response, @additional_info)
    end

    private

    def circuit
      Circuitbox.circuit(:journey_service, CircuitConstants.get_config[:journey_service])
    end
  end
end
