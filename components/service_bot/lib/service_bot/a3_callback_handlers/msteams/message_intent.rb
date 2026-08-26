# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class MessageIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        MESSAGE_HANDLER = {
          KNOWLEDGE_SOURCE: ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent,
          SHOW_MY_TICKETS: ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowMyTickets,
          SHOW_SPECIFIC_TICKET: ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowSpecificTicket,
          SHOW_MY_APPROVALS: ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowMyApprovals,
          REQUIRE_ACTION: ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent
        }.with_indifferent_access
        MESSAGE_HANDLER.default = ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent
        MESSAGE_HANDLER.freeze

        def call
          MESSAGE_HANDLER[handler_key].new(params: @params).call
        end

        private

        def handler_key
          return :KNOWLEDGE_SOURCE if knowledge_source_annotations

          message_source_type
        end

        def message_source_type
          first_message[:message_source_type]
        end
      end
    end
  end
end
