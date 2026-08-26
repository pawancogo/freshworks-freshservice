# frozen_string_literal: true

module ServiceBot
  module Services
    module A3
      class FreddyStyleParams < ServiceBot::A3CallbackHandlers::BaseIntent
        MESSAGE_SOURCE_TO_FREDDY_INTENT_TYPE = {
          'SMALL_TALK' => 'smalltalk',
          'SHOW_MY_TICKETS' => 'static_actions',
          'SHOW_SPECIFIC_TICKET' => 'static_actions',
          'SHOW_MY_APPROVALS' => 'static_actions',
          'UNKNOWN' => 'unknown',
          'FORM_FALLBACK' => 'form_fallback',
        }.freeze

        def self.build(params)
          new(params).to_h
        end

        def initialize(params)
          super(params: params)
        end

        def to_h
          {
            channel_context: channel_context,
            responses: [response_entry]
          }
        end

        private

        def response_entry
          {
            intent_type: intent_type,
            intent_meta: {},
            query_text: markdown_text
          }.compact
        end

        def intent_type
          MESSAGE_SOURCE_TO_FREDDY_INTENT_TYPE[message_source_type].to_s.downcase
        end

        def message_source_type
          first_message.dig(:message_source_type)
        end
      end
    end
  end
end
