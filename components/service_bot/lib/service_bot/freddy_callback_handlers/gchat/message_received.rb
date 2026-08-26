# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      class MessageReceived
        INTENT_HANDLER = {
          unknown: ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent,
          loading: ServiceBot::FreddyCallbackHandlers::Gchat::LoadingIntent,
          smalltalk: ServiceBot::FreddyCallbackHandlers::Gchat::SmalltalkIntent,
          static_actions: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActionsIntent,
          create_service_request: ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequestIntent,
          create_service_request_edited: ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequestIntent,
          solution_articles: ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticlesIntent,
          service_items: ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItemsIntent,
          service_request_multiturn: ServiceBot::FreddyCallbackHandlers::Gchat::ServiceRequestMultiturn,
          review_service_request: ServiceBot::FreddyCallbackHandlers::Gchat::SrReview,
          create_service_request_partial_form: ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill,
          create_service_request_complex_form: ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill
        }.with_indifferent_access

        INTENT_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent

        def initialize(params:)
          @params = params
        end

        def call
          track_metrics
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
          VirtualAgent::Metrics.new(type: intent_type, params: @params, source: :gchat).call
        end
      end
    end
  end
end
