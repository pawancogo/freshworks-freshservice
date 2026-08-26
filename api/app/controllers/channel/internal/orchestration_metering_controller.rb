# frozen_string_literal: true

module Channel
  module Internal
    class OrchestrationMeteringController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      skip_before_action :load_object

      SUCCESS_RESPONSE = { status: 'success', message: 'Transaction counted successfully' }.freeze
      ALLOWED_RESPONSE = { status: 'allowed', message: 'Transaction allowed' }.freeze
      DENIED_RESPONSE  = { status: 'denied', message: 'Transaction limit reached' }.freeze

      def increment_orchestration_usage
        if metering_handler.permitted?
          metering_handler.orchestration_increment_count
          @response_data = SUCCESS_RESPONSE
        else
          @response_data = DENIED_RESPONSE
        end

        render '/response'
      end

      def check_orchestration_allowed
        if metering_handler.permitted?
          @response_data = ALLOWED_RESPONSE
        else
          @response_data = DENIED_RESPONSE
        end

        render '/response'
      end

      private

      def metering_handler
        @metering_handler ||= Handler::MeteringHandler.new(:orchestration)
      end
    end
  end
end
