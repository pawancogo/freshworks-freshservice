# frozen_string_literal: true

module Karafka
  module Freddy
    # Routes ex_feature_onboard Kafka payloads by Central feature name (model_properties.name).
    class FeatureOnboardingService < ApplicationService
      ONBOARD_SERVICE_BY_CENTRAL_NAME = {
        ::Freddy::CopilotConstants::CENTRAL_FEATURE_MAPPING[:similar_incident_suggester] => 'StsOnboardingService'
      }.freeze

      def initialize(event:, payload:)
        @event = event
        @payload = payload.to_h.with_indifferent_access
      end

      def call
        return if model_properties_name.blank?

        class_name = ONBOARD_SERVICE_BY_CENTRAL_NAME[model_properties_name.to_s]
        raise ArgumentError, "Unknown Freddy copilot onboarding service: #{model_properties_name.inspect}" if class_name.blank?

        service_class = "Karafka::Freddy::#{class_name}".safe_constantize
        raise ArgumentError, "Unknown Freddy copilot onboarding service: Karafka::Freddy::#{class_name}" if service_class.nil?

        service_class.new(event: @event, payload: @payload).call
      end

      private

      def model_properties_name
        @model_properties_name ||= @payload[:model_properties].presence&.with_indifferent_access&.dig(:name).presence
      end
    end
  end
end
