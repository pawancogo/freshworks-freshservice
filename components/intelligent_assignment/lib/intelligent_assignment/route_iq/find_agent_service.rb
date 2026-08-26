# frozen_string_literal: true
module IntelligentAssignment
  module RouteIq
    class FindAgentService < ::ApplicationService
      attr_reader :payload, :path, :gate_way_service, :options

      def initialize(payload: {}, path: , gate_way_service: RouteIq::Gateway::Service, options: {})
        @payload = payload
        @path = path
        @gate_way_service = gate_way_service
        @options = options
      end

      def call
        gate_way_service.new(
          endpoint: end_point,
          method: :post,
          payload: payload,
          options: options
        ).perform
      end

      def end_point
        format(IntelligentAssignment::RouteIq::Constants::BASE_CHANNEL_URL, path: path)
      end
    end
  end
end
