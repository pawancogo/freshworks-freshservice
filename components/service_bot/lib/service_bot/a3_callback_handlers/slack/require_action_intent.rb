# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class RequireActionIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        HANDLER = {
          DM: ServiceBot::A3CallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler,
          GROUP: ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PublicHandler
        }.with_indifferent_access.freeze

        def call
          return default_to_simple_message_intent if service_item_data.blank?
          HANDLER[type].new(params: freddy_params).call
        end

        private

        def default_to_simple_message_intent
          ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent.new(params: @params).call
        end

        def type
          (dm_scope? || item&.private_item? || form_filling_in_progress?) ? 'DM' : 'GROUP'
        end

        def item
          catalog_item_from_service_item_data
        end

        def freddy_params
          @params.merge(
            conversation_id: conversation_id,
            query_text: markdown_text,
            responses: [{ message_text: message }]
          )
        end

        def form_filling_in_progress?
          form_completion_type.eql?('PARTIAL')
        end
      end
    end
  end
end
