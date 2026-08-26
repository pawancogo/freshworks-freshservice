# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class MessageReceived
        INTENT_HANDLER = {
          "MESSAGE" => ServiceBot::A3CallbackHandlers::Portal::MessageIntent,
          "FEEDBACK" => ServiceBot::A3CallbackHandlers::Portal::FeedbackIntent,
          "FORM_FALLBACK" => ServiceBot::A3CallbackHandlers::Portal::FormFallbackIntent,
          "UNKNOWN" => ServiceBot::A3CallbackHandlers::Portal::UnknownIntent,
          "SUGGEST_TICKET_CREATION" => ServiceBot::A3CallbackHandlers::Portal::SuggestTicketCreationIntent,
          "TICKET_OWNERSHIP_MISMATCH" => ServiceBot::A3CallbackHandlers::Common::TicketOwnershipMismatchIntent
        }.with_indifferent_access
        INTENT_HANDLER.default = ServiceBot::A3CallbackHandlers::Portal::MessageIntent

        def initialize(params:)
          @params = params
        end

        def call
          track_metrics
          INTENT_HANDLER[intent_type].new(params: @params).call
        end

        private

        def intent_type
          @params[:intent]
        end

        def track_metrics
          VirtualAgent::Metrics.new(type: intent_type, params: metrics_params, source: :support_portal).call
        end

        def metrics_params
          h = @params.respond_to?(:to_unsafe_h) ? @params.to_unsafe_h : @params.to_h
          h.with_indifferent_access.merge(
            user_id: @params[:product_user_id],
            channel_context: @params.dig(:metadata, :channel_context)
          )
        end
      end
    end
  end
end
