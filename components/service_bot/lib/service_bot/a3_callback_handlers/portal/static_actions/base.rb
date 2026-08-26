# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      module StaticActions
        class Base < ServiceBot::A3CallbackHandlers::Portal::BaseIntent
          private

          def message_payload
            {
              mime_type: mime_type,
              message_id: message_id,
              content: build_content.to_json,
              metadata: build_metadata
            }
          end

          def build_metadata
            meta = {
              trace_id: message_id,
              conversation_id: conversation_id,
              annotations: action_annotations
            }
            meta[:actions] = action_buttons if tickets.present?
            meta
          end

          def action_buttons
            []
          end

          def request_status
            parse_json_body(system_action_annotation&.dig(:request, :body))&.dig(:status)
          end
        end
      end
    end
  end
end
