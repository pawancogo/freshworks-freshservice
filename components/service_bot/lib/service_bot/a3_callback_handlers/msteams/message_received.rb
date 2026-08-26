# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class MessageReceived < ServiceBot::A3CallbackHandlers::BaseIntent
        INTENT_HANDLER = {
          "MESSAGE" => ServiceBot::A3CallbackHandlers::Msteams::MessageIntent,
          "CREATE_SERVICE_REQUEST" => ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent,
          "FEEDBACK" => ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent,
          "FORM_FALLBACK" => ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent,
          "UNKNOWN" => ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent,
          "SUGGEST_TICKET_CREATION" => ServiceBot::A3CallbackHandlers::Msteams::SuggestTicketCreationIntent,
          "TICKET_OWNERSHIP_MISMATCH" => ServiceBot::A3CallbackHandlers::Common::TicketOwnershipMismatchIntent
        }.with_indifferent_access
        INTENT_HANDLER.default = ServiceBot::A3CallbackHandlers::Msteams::MessageIntent

        def initialize(params:)
          @params = params
        end

        def call
          track_metrics
          INTENT_HANDLER[intent_type].new(params: @params.merge(channel_context: channel_context)).call
        end

        private

        def intent_type
          @params[:intent]
        end

        def track_metrics
          VirtualAgent::Metrics.new(type: intent_type, params: metrics_params, source: :ms_teams).call
        end

        def metrics_params
          @params.merge(
            user_id: @params[:product_user_id],
            channel_context: channel_context
          )
        end
      end
    end
  end
end
