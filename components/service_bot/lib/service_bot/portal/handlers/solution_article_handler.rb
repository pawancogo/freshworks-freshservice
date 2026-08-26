# frozen_string_literal: true

module ServiceBot
  module Portal
    module Handlers
      class SolutionArticleHandler < ServiceBot::Portal::Handlers::BaseIntentHandler
        def mime_type
          'text/md'
        end

        def extract_sources
          (internal_articles + external_articles).map do |article|
            {
              id: article.id,
              title: article.title,
              url: article.direct_url,
              is_external: article.external?
            }
          end
        end

        private

        def summary_text
          response.dig(:intent_meta, :summarized_content)
        end

        def internal_articles
          @_internal_articles ||= ServiceBot::Intents::SolutionArticles.new(
            response.merge(
              limit: articles_payload.size,
              conversation_id: response[:conversation_id],
              message_id: response[:message_id]
            )
          ).process || []
        end

        def external_articles
          @_external_articles ||= articles_payload
            .filter_map do |a|
              next unless a[:source_type] == 'external'
              OpenStruct.new(
                id: a[:id_at_source],
                title: a[:title_text],
                external?: true,
                direct_url: a[:document_uri]
              )
            end
        end

        def articles_payload
          @_articles_payload ||= response.dig(:intent_meta, :articles) || []
        end
      end
    end
  end
end
