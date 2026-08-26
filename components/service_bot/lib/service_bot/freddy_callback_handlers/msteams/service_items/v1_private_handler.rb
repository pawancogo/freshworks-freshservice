# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module ServiceItems
        class V1PrivateHandler
          def initialize(items:, params:)
            @items = items
            @params = params
          end

          def call
            post_item_suggestions_to_dm
          end

          private

          def post_item_suggestions_to_dm
            ServiceBot::Actions::V1::PostMessage.new(payload: item_suggestions_payload).call
          end

          def item_suggestions_payload
            ServiceBot::Message::PayloadFactory.new(template: :service_items_list, values: template_values, to: ServiceBot.email_from_params(@params), params: @params).call
          end

          def template_values
            ServiceBot::Msteams::TemplateValues::ServiceItems.new(params: template_params).call
          end

          def template_params
            {
              params: @params,
              result_items: @items,
              scope: 'DM'
            }
          end
        end
      end
    end
  end
end
