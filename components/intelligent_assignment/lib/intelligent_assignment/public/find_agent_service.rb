# frozen_string_literal: true
module IntelligentAssignment
  module Public
    class FindAgentService
      attr_reader :payload, :path, :service

      def initialize(payload: {}, path:, service: RouteIq::FindAgentService)
        @payload = payload
        @path = path
        @service = service
      end

      def call
        validator = ServiceValidators::FindAgentValidator.new(
          payload: payload,
          path: path
        )
        raise ArgumentError, "Invalid parameters for FindAgentService" unless validator.valid?
        response = service.call(payload: payload, path: path)
        Rails.logger.info("Agent Suggestion response: #{response.inspect}")
        response
      rescue => e
        raise e
      end
    end
  end
end
