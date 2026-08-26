# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class SuggestTicketCreationIntent < BaseIntent
        private

        def post_message_to_handler
          store_ticket_summary_in_redis
          super
        end

        def template_name
          :simple_message
        end

        def template_params
          {
            message: message_text.presence || I18n.t('answer_bot.templates.raise_a_ticket_message'),
            raise_a_ticket: true
          }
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
