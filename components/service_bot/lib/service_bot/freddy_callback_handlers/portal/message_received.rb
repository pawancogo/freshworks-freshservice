# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class MessageReceived
        INTENT_HANDLER = {
          smalltalk: ServiceBot::FreddyCallbackHandlers::Portal::SmalltalkIntent,
          solution_articles: ServiceBot::FreddyCallbackHandlers::Portal::SolutionArticlesIntent,
          solution_articles_multiturn: ServiceBot::FreddyCallbackHandlers::Portal::SolutionArticlesMultiturnIntent,
          unknown: ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent,
          service_items: ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsIntent,
          create_service_request: ServiceBot::FreddyCallbackHandlers::Portal::CreateServiceRequestIntent,
          service_request_multiturn: ServiceBot::FreddyCallbackHandlers::Portal::ServiceRequestMultiturnIntent,
          create_service_request_partial_form: ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent,
          create_service_request_complex_form: ServiceBot::FreddyCallbackHandlers::Portal::SrComplexFormFillIntent,
          review_service_request: ServiceBot::FreddyCallbackHandlers::Portal::SrReviewIntent,
          static_actions: ServiceBot::FreddyCallbackHandlers::Portal::StaticActionsIntent,
          loading: ServiceBot::FreddyCallbackHandlers::Portal::LoadingIntent
          # TODO add other intents
        }.with_indifferent_access
        INTENT_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent

        def initialize(params:)
          @params = params
        end

        def call
          track_metrics
          INTENT_HANDLER[intent_type].new(params: @params).call
        end

        private

        def intent_type
          freddy_response[:intent_type]
        end

        def freddy_response
          @params[:responses][0]
        end

        def track_metrics
          VirtualAgent::Metrics.new(type: intent_type, params: @params, source: :support_portal).call
        end
      end
    end
  end
end
