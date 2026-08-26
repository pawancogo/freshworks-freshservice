# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module ServiceRequest
        class RequestedItemFormOpen
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::ExperienceHandler::Msteams::ServiceRequest::Helper

          def initialize(params:, errors: nil)
            @params = params
            @errors = errors
          end

          def call
            item_access? ? success_view : error_view
          end

          private

          def success_view
            send_freddy_feedback
            sr_success_form_view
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
              item: Catalog::ItemBlueprint.render_as_hash(item, { params: @params.deep_merge(teamsPayload: payload, v2_flow: true), view: :channel_form, errors: @errors }),
              trace_id: trace_id,
              scope: scope,
              conversation_id: payload['conversation_id'],
              ext_conversation_id: payload['ext_conversation_id'] || @params.dig(:action_block, :payload, :conversation, :id),
              ext_conversation_type: payload['ext_conversation_type'] || @params.dig(:action_block, :payload, :conversation, :conversationType)
            }
          end

          def send_freddy_feedback
            return unless payload['freddy_feedback']
            ServiceBot::Freddy::Feedback.new(trace_id: payload['trace_id'], property: payload['freddy_feedback'], params: freddy_feedback).call
          end

          def freddy_feedback
            { conversation_id: payload['conversation_id'], event_source: ServiceBot::EVENT_SOURCE[:ms_teams] }
          end

          def sr_success_form_view
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :requested_item_form_open,
              template_params: template_params.deep_symbolize_keys!
            ).task_fetch_payload
          end
        end
      end
    end
  end
end
