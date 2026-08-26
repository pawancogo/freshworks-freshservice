# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module ServiceRequest
        class OpenServiceRequestForm
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::ExperienceHandler::Msteams::ServiceRequest::Helper
          include ServiceBot::Helpers::AccountDomainHelper

          def initialize(params:)
            @params = params
          end

          def call
            send_freddy_feedback
            item_access? ? success_view : error_view
          end

          private

          def send_freddy_feedback
            ServiceBot::Freddy::Feedback.new(trace_id: trace_id,
                                             property: "click_place_request:#{catalog_item_id}",
                                             params: freddy_feedback_payload).call
          end

          def freddy_feedback_payload
            {
              is_helpful: true,
              event_source: ServiceBot::EVENT_SOURCE[:ms_teams],
              item_display_id: catalog_item_id,
              conversation_id: payload['conversation_id']
            }
          end

          def success_view
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :place_service_request_form,
              template_params: template_params
            ).task_fetch_payload
          end

          def error_view
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :_error_card,
              template_params: {
                message: error_message
              }
            ).task_fetch_payload
          end

          def template_params
            {
              item: Catalog::ItemBlueprint.render_as_hash(item, view: :channel_info),
              trace_id: trace_id,
              scope: scope,
              portal_url: portal_url,
              conversation_id: payload['conversation_id'],
              ext_conversation_id: @params.dig(:action_block, :payload, :conversation, :id),
              ext_conversation_type: @params.dig(:action_block, :payload, :conversation, :conversationType)
            }
          end

          def catalog_item_id
            payload['display_id']
          end

          def portal_url
            "#{account_domain}/support/catalog/items/#{catalog_item_id}?trace_id=#{trace_id}&advice_type=service_item_suggest"
          end
        end
      end
    end
  end
end
