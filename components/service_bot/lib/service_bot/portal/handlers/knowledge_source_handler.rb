# frozen_string_literal: true

module ServiceBot
  module Portal
    module Handlers
      class KnowledgeSourceHandler < ServiceBot::Portal::Handlers::BaseIntentHandler
        ANNOTATION_SOURCE_HANDLERS = {
          solution_article: :source_from_solution_article,
          reference_link: :source_from_reference_or_file,
          file: :source_from_reference_or_file
        }.freeze

        def mime_type
          'text/md'
        end

        def extract_sources
          annotations.filter_map { |annotation| source_from_annotation(annotation) }
        end

        private

        def source_from_annotation(annotation)
          handler = ANNOTATION_SOURCE_HANDLERS[annotation[:type].to_sym]
          return nil unless handler

          send(handler, annotation.dig(:data))
        end

        def source_from_solution_article(data)
          return nil if data.blank?

          article = find_article(data.dig(:id))
          build_source_from_data(data, url: article&.direct_url)
        end

        def find_article(article_id)
          return nil if article_id.blank?

          Account.current.solution_articles.exclude_archived_ws.find_by(id: article_id)
        end

        def source_from_reference_or_file(data)
          build_source_from_data(data)
        end

        def build_source_from_data(data, url: nil)
          return nil if data.blank?

          build_source(
            id: data.dig(:id),
            title: data.dig(:label),
            url: url.presence || data.dig(:url).presence || ''
          )
        end

        def build_source(id:, title:, url:)
          { id: id, title: title, url: url.presence || '' }
        end

        def annotations
          @annotations ||= Array(@params.dig(:responses, 0, :annotations)).compact.filter_map do |annotation|
            next unless annotation.is_a?(Hash)

            annotation = annotation.with_indifferent_access
            annotation if annotation[:show_reference] == true && annotation[:type].present?
          end
        end
      end
    end
  end
end
