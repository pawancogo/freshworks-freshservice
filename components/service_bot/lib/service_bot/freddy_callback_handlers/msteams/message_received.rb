# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      class MessageReceived
        include ServiceBot::FreddyCallbackHandlers::AttachmentSummaryHandler
        INTENT_HANDLER = {
          solution_articles: ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent,
          service_items: ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent,
          hybrid: ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent,
          smalltalk: ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent,
          static_actions: ServiceBot::FreddyCallbackHandlers::Msteams::StaticActionsIntent,
          unknown: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent,
          loading: ServiceBot::FreddyCallbackHandlers::Msteams::LoadingIntent,
          solution_articles_multiturn: ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesMultiturn,
          service_request_multiturn: ServiceBot::FreddyCallbackHandlers::Msteams::ServiceRequestMultiturn,
          create_service_request_partial_form: ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill,
          review_service_request: ServiceBot::FreddyCallbackHandlers::Msteams::SrReview,
          create_service_request: ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequestIntent,
          create_service_request_edited: ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequestIntent,
          create_service_request_complex_form: ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill
        }.with_indifferent_access

        INTENT_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent

        def initialize(params:)
          @params = params.with_indifferent_access
        end

        def call
          track_metrics
          handle_attachment_processing_status if Account.current.mee_multi_modal_support?
          INTENT_HANDLER[intent_type].new(params: @params).call
        end

        private

        def freddy_response
          @params[:responses][0]
        end

        def intent_type
          freddy_response[:intent_type]
        end

        def track_metrics
          VirtualAgent::Metrics.new(type: intent_type, params: @params, source: :ms_teams).call
        end
      end
    end
  end
end
