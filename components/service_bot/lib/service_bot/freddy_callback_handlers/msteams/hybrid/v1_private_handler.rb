# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module Hybrid
        class V1PrivateHandler
          def initialize(params:, articles:, items:, hybrid_results:)
            @params = params
            @result_articles = articles
            @result_items = items
            @hybrid_results = hybrid_results
          end

          def call
            post_suggestions_to_dm
          end

          def post_suggestions_to_dm
            ServiceBot::Actions::V1::PostMessage.new(payload: hybrid_suggestions_payload).call
          end

          def hybrid_suggestions_payload
            ServiceBot::Message::PayloadFactory.new(template: :hybrid_response_list, values: template_values, to: ServiceBot.email_from_params(@params), params: @params).call
          end

          def template_values
            ServiceBot::Msteams::TemplateValues::Hybrid.new(template_params: template_params).call
          end

          def template_params
            {
              params: @params,
              result_articles: @result_articles,
              result_items: @result_items,
              hybrid_results: @hybrid_results,
              scope: 'DM'
            }
          end
        end
      end
    end
  end
end
