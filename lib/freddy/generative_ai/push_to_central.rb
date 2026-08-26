# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class PushToCentral
      def initialize(model_properties:)
        @agent = User.current
        @model_properties = model_properties
      end

      def call
        Rails.logger.info("Copilot Event Params :::::: #{copilot_event_params}")
        @agent.safe_send(:push_to_central_v2, copilot_event_params)
      end

      private

      def copilot_event_params
        @agent.collect_properties_v2.merge(
          central_properties: @model_properties,
          payload_type: 'freddy_copilot_usage_activity',
          payload_version: ::Central::RuleSetConstant::PAYLOAD_VERSION[:freddy_copilot_usage_activity]
        )
      end
    end
  end
end
