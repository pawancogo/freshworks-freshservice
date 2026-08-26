# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class KnowledgeSourceIntent
        # Shared MS Teams knowledge card template params for DM vs group handlers.
        module KnowledgeSourceTemplateParams
          def knowledge_source_template_params
            base_payload = ServiceBot::Services::A3::KnowledgeSourcePayload.new(params: @params).payload
            base_payload.merge(
              plain_message: ServiceBot::A3::HtmlToPlainText.sanitize(base_payload[:message]),
              citations: citations(base_payload[:sources])
            )
          end

          def citations(sources)
            Array(sources).compact.map { |source| build_url(source) }
          end

          def build_url(source)
            title = source[:title].to_s
            url = source[:url].to_s
            return title if url.blank?

            "📖 [#{title}](#{url})"
          end
        end
      end
    end
  end
end
