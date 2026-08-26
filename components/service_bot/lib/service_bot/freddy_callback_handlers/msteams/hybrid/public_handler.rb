# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module Hybrid
        class PublicHandler
          def initialize(params:, articles:, items:, hybrid_results:)
            @params = params
            @result_articles = articles
            @result_items = items
            @hybrid_results = hybrid_results
          end

          def call
            post_suggestions_in_channel
          end

          private

          def post_suggestions_in_channel
            ServiceBot::Actions::PostMessage.new(payload: hybrid_suggestions_payload).call
          end

          def hybrid_suggestions_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :hybrid_response_list_msteams,
              template_params: template_values).teams_channel_payload
          end

          def template_params
            {
              params: @params,
              result_articles: @result_articles,
              result_items: @result_items,
              hybrid_results: @hybrid_results,
              scope: 'GROUP'
            }
          end

          def template_values
            @_template_values ||= ServiceBot::Msteams::TemplateValues::Hybrid.new(template_params: template_params).call
          end
        end
      end
    end
  end
end
