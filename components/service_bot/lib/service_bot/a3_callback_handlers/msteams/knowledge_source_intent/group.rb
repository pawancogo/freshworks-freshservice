# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class KnowledgeSourceIntent
        class Group < ServiceBot::A3CallbackHandlers::BaseIntent
          include KnowledgeSourceTemplateParams

          def call
            ServiceBot::Actions::PostMessage.new(payload: knowledge_source_payload).call
          end

          private

          def knowledge_source_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :knowledge_source_message_msteams,
              template_params: knowledge_source_template_params
            ).teams_channel_payload
          end
        end
      end
    end
  end
end
