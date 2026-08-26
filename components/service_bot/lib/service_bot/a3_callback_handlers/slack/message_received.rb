# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class MessageReceived < ServiceBot::A3CallbackHandlers::BaseIntent
        INTENT_HANDLER = {
          MESSAGE: ServiceBot::A3CallbackHandlers::Slack::MessageIntent,
          CREATE_SERVICE_REQUEST: ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent,
          FEEDBACK: ServiceBot::A3CallbackHandlers::Slack::FeedbackIntent,
          FORM_FALLBACK: ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent,
          UNKNOWN: ServiceBot::A3CallbackHandlers::Slack::UnknownIntent,
          SUGGEST_TICKET_CREATION: ServiceBot::A3CallbackHandlers::Slack::SuggestTicketCreationIntent,
          TICKET_OWNERSHIP_MISMATCH: ServiceBot::A3CallbackHandlers::Common::TicketOwnershipMismatchIntent
        }.with_indifferent_access
        INTENT_HANDLER.default = ServiceBot::A3CallbackHandlers::Slack::MessageIntent

        def initialize(params:)
          @params = params
        end

        def call
          track_metrics
          auto_ticket_actions
          INTENT_HANDLER[intent_type].new(params: @params.merge(channel_context: channel_context)).call
        end

        private

        def intent_type
          @params[:intent]
        end

        def track_metrics
          VirtualAgent::Metrics.new(type: intent_type, params: metrics_params, source: :slack).call
        end

        def metrics_params
          @params.to_unsafe_h.with_indifferent_access.merge(
            user_id: @params[:product_user_id],
            channel_context: channel_context
          )
        end

        def auto_ticket_actions
          return unless Account.current.mee_slack_auto_ticket_creation?
          freddy_style_params = ServiceBot::Services::A3::FreddyStyleParams.build(@params)
          ServiceBot::Services::GroupThreadTicketCreator.new(params: freddy_style_params).call
          ServiceBot::Services::AutoTicketReplyCreator.new(params: freddy_style_params).call
        end
      end
    end
  end
end
