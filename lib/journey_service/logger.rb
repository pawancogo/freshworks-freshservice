# frozen_string_literal: true
module JourneyService
  class Logger
    attr_accessor :log_uuid

    def initialize(uuid)
      @log_uuid = uuid || UUIDTools::UUID.timestamp_create.hexdigest
    end

    def log_info(request, response, additional_info)
      endpoint = request.url
      request_method = request.original_options[:method]
      request_params = request.original_options[:params]
      output = []
      output << "request_method=#{request_method}"
      output << "endpoint=#{endpoint}"
      output << "response_code=#{response.code}"
      additional_info.each { |k, v| output << "#{k}=#{v}" }
      output << "request_params=#{request_params}" if request_params
      log(output.join(', '))
    end

    private

    def timestamp
      Time.zone.now.utc.strftime('%Y-%m-%d %H:%M:%S.%L')
    end

    def log(message)
      FsLogger.journey_service_requests("[#{log_uuid}] [#{timestamp}] #{message}")
    rescue Exception => e
      Rails.logger.error("[#{log_uuid}] Exception occurred while logging :: #{e.message}")
      NewRelic::Agent.notice_error(e)
    end
  end
end
