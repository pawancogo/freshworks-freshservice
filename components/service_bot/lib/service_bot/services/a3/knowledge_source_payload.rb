# frozen_string_literal: true

module ServiceBot
  module Services
    module A3
      class KnowledgeSourcePayload < ServiceBot::A3CallbackHandlers::BaseIntent
        ANNOTATION_SOURCE_HANDLERS = {
          solution_article: :source_from_solution_article,
          reference_link: :source_from_reference_or_file,
          file: :source_from_reference_or_file
        }.freeze

        def payload
          {
            message: message,
            sources: extract_sources
          }
        end

        private

        def extract_sources
          annotations.filter_map do |annotation|
            next unless annotation.with_indifferent_access[:show_reference] == true

            source_from_annotation(annotation)
          end
        end

        def source_from_annotation(annotation)
          handler = ANNOTATION_SOURCE_HANDLERS[annotation[:type].to_sym]
          return nil unless handler

          send(handler, annotation.dig(:data))
        end

        def source_from_solution_article(data)
          article = Account.current.solution_articles.exclude_archived_ws.find_by(id: data.dig(:id))
          build_source(id: data.dig(:id), title: data.dig(:label), url: article&.direct_url)
        end

        def source_from_reference_or_file(data)
          build_source(id: data.dig(:id), title: data.dig(:label), url: data.dig(:url))
        end

        def build_source(id:, title:, url:)
          {
            id: id,
            title: title,
            url: url || ''
          }
        end
      end
    end
  end
end
