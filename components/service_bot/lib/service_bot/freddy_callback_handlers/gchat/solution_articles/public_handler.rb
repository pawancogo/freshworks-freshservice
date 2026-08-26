# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SolutionArticles
        class PublicHandler
          include ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::Payload
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(articles:, params:)
            @articles = articles
            @params = params
          end

          def call
            post_article_suggestions_in_channel
          end

          private

          def post_article_suggestions_in_channel
            post_or_update_message(article_suggestions_payload)
          end

          def article_suggestions_payload
            article_suggestions.channel_payload
          end

          def public?
            true
          end

          def scope
            @params[:channel_context][:scope]
          end
        end
      end
    end
  end
end
