# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class MessageIntent < BaseIntent
        MESSAGE_SOURCE_HANDLER = {
          'SHOW_MY_TICKETS' => ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyTickets,
          'SHOW_SPECIFIC_TICKET' => ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowSpecificTicket,
          'SHOW_MY_APPROVALS' => ServiceBot::A3CallbackHandlers::Portal::StaticActions::ShowMyApprovals
        }.with_indifferent_access.freeze

        def call
          if source_handler
            source_handler.new(params: @params).call
          else
            super
          end
        end

        private

        def source_handler
          MESSAGE_SOURCE_HANDLER[message_source_type]
        end

        def message_source_type
          message[:message_source_type]
        end

        def template_name
          knowledge_source_annotations ? :knowledge_source : :simple_message
        end

        def template_params
          { message: message_text }
        end
      end
    end
  end
end
