# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class KnowledgeSourceIntent
        # V1 MS Teams accounts cannot post to a channel via the V2 collab API and do
        # not participate in the GROUP→DM context-switch flow. This handler therefore
        # posts only the article-summary DM card via V1::PostMessage, and skips the
        # channel hint, Redis context-switch metadata and any context_switch payload keys.
        class V1DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          include KnowledgeSourceTemplateParams

          def call
            ServiceBot::Actions::V1::PostMessage.new(payload: payload).call
          end

          private

          def payload
            ServiceBot::Message::PayloadFactory.new(
              template: :a3_msteams_knowledge_source_summary,
              values: summarized_values,
              to: channel_context&.dig(:user_email),
              params: payload_factory_params
            ).call
          end

          def summarized_values
            { summarized_content: knowledge_source_template_params[:plain_message] }
          end

          # Adapt A3 params (channel_context lives under :metadata) to the shape
          # ServiceBot::Message::PayloadFactory expects (channel_context at root).
          def payload_factory_params
            @params.merge(channel_context: channel_context || {})
          end
        end
      end
    end
  end
end
