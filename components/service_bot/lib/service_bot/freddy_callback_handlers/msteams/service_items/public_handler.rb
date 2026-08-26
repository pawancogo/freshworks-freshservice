# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module ServiceItems
        class PublicHandler
          def initialize(items:, params:)
            @items = items
            @params = params
          end

          def call
            post_item_suggestions_in_channel
          end

          private

          def post_item_suggestions_in_channel
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :service_items,
              template_params: template_values
            ).teams_channel_payload
          end

          def template_values
            ServiceBot::Msteams::TemplateValues::ServiceItems.new(params: template_params).call
          end

          def template_params
            {
              params: @params,
              result_items: @items,
              scope: 'GROUP'
            }
          end
        end
      end
    end
  end
end
