# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class CallbackService
      # Write a separate handler when you want to handle the callback response.
      # Default handler will only send the message to RTS
      # To send RTS message, Call 'Rts::Sender' if you have your own callback handler
      HANDLER_TYPE = {
        response_suggester: Freddy::GenerativeAi::ResponseSuggesterHandler,
        ticket_summary: Freddy::GenerativeAi::TicketSummaryHandler,
        resolved_similar_tickets_summary: Freddy::GenerativeAi::ResolvedSimilarTicketsSummaryHandler,
        ticket_resolution_notes: Freddy::GenerativeAi::TicketResolutionNotesHandler,
        article_generator: Freddy::GenerativeAi::RtsTempSpecialCharHandler,
        writing_assistant: Freddy::GenerativeAi::RtsTempSpecialCharHandler,
        conversation_summary: Freddy::GenerativeAi::CollabConversationSummaryHandler,
        lang_detect: Freddy::GenerativeAi::LangDetectHandler,
        lang_translate: Freddy::GenerativeAi::TranslateHandler,
        freddy_pir: Freddy::GenerativeAi::PostIncidentReportHandler,
        follow_up: Freddy::GenerativeAi::IntentSuggesterHandler,
        confirm_resolution: Freddy::GenerativeAi::IntentSuggesterHandler,
        acknowledgement: Freddy::GenerativeAi::IntentSuggesterHandler,
        more_info: Freddy::GenerativeAi::IntentSuggesterHandler,
        prefilled_incident_summary: Freddy::GenerativeAi::PrefilledIncidentSummaryHandler
      }.with_indifferent_access

      HANDLER_TYPE.default = Freddy::GenerativeAi::PushToRts

      def initialize(params:)
        @params = params
        @context_type = params[:context][:context_type]
        Rails.logger.tagged('Reply translation') { Rails.logger.info("GenerativeAi callbacks - #{params} - context_type: #{@context_type}") }
      end

      def call
        HANDLER_TYPE[@context_type].new(params: @params).call
      end
    end
  end
end
