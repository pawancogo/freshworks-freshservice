# frozen_string_literal: true
module IntelligentAssignment
  module RouteIq
    class AccountService < ::ApplicationService
      attr_reader :operation, :payload, :gate_way_service, :options

      def initialize(operation: 'get', payload: {}, gate_way_service: RouteIq::Gateway::Service, options: {})
        @operation = operation
        @payload = payload
        @gate_way_service = gate_way_service
        @options = options.with_indifferent_access || {}
      end

      def call
        gate_way_service.new(
          endpoint: endpoint,
          method: http_method,
          payload: payload,
          options: options
        ).perform
      end

      private

      def endpoint
        path = format(IntelligentAssignment::RouteIq::Constants::PATHS[:account][operation.to_sym], account_id: account_id)
        format(IntelligentAssignment::RouteIq::Constants::BASE_CHANNEL_URL, path: path)
      end

      def account_id
        Account.current&.id || options[:account_id]
      end

      def http_method
        case operation
        when 'create'
          :POST
        when 'delete'
          :DELETE
        when 'update'
          :PUT
        when 'get'
          :GET
        end
      end
    end
  end
end
