# frozen_string_literal: true

module VirtualAgent
  class FreddyProxy < HttpBaseProxy
    def call
      log_request
      response = super
      log_response(response)
      response
    end

    def log_request
      Rails.logger.info "Request: uuid: #{Thread.current[:message_uuid]} timestamp: #{Time.now.utc} payload: #{@body.to_json}, url: #{@url}, method: #{@request_method}"
    end

    def log_response(response)
      Rails.logger.info "Response: uuid: #{Thread.current[:message_uuid]} timestamp: #{Time.now.utc} #{response.body} , status: #{response.status}"
    end
  end
end
