# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      # Parses the JSON string sent on Google Chat CARD_CLICKED (button parameters).
      module CardClickPayload
        class << self
          # JSON-serialized hash from payload.action.parameters[0].value or payload.common.parameters.value
          def raw_json_string(params)
            payload = params.dig('action_block', 'payload')
            return if payload.nil?

            action_value = payload.dig('action', 'parameters', 0, 'value')
            return action_value if action_value.present?

            payload.dig('common', 'parameters', 'value')
          end

          def parse(params)
            raw = raw_json_string(params)
            return {} if raw.blank?

            JSON.parse(raw)
          rescue JSON::ParserError
            {}
          end
        end
      end
    end
  end
end
