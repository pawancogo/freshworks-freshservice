# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class SuggestTicketCreationIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        HANDLER = {
          DM: ServiceBot::A3CallbackHandlers::Slack::SuggestTicketCreationIntent::Dm,
          GROUP: ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::RaiseTicket
        }.with_indifferent_access.freeze

        def call
          store_ticket_summary_in_redis
          HANDLER[handler_key].new(params: @params.merge(message: message)).call
        end

        private

        def handler_key
          group_scope? ? :GROUP : :DM
        end

        def store_ticket_summary_in_redis
          summary = @params.dig(:intent_params, :ticket_summary)
          return if summary.blank? || conversation_id.blank?

          ::Freddy::GenerativeAi::PrefilledIncidentSummaryHandler.new(
            params: {
              context: { conversation_id: conversation_id },
              messages: {
                subject: summary[:subject].presence || '',
                conversation_summary: summary[:description].presence || ''
              }
            }
          ).call
        end
      end
    end
  end
end
