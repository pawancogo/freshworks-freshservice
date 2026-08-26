# frozen_string_literal: true
module SkillCore
  module AgentSkills
    class Base
      attr_reader :params, :response, :error, :status_code

      def initialize(params:)
        @params = params
      end

      def call
        gateway_response = RouteIq::Gateway::Service.new(endpoint: endpoint, method: http_method, payload: payload).perform
        @status_code = gateway_response.status
        process_response(gateway_response)
      rescue StandardError => e
        SkillCore::Logger.log_error(exception: e, current_account_id: Account.current&.id)
        @error = e.message
        @status_code = 500
        self
      end

      def success?
        error.nil? && status_code.between?(200, 299)
      end

      private

      def endpoint
        raise NotImplementedError, 'Subclass must implement `endpoint`'
      end

      def http_method
        raise NotImplementedError, 'Subclass must implement `http_method`'
      end

      def payload
        {}
      end

      def process_response(gateway_response)
        begin
          response = JSON.parse(gateway_response.body)
          (@status_code == 200) ? succeed(response || {}) : fail(response)
        rescue JSON::ParserError
          fail(gateway_response.body)
        end
      end

      def succeed(data)
        @response = data
        self
      end

      def fail(message)
        @error = message
        self
      end
    end
  end
end
