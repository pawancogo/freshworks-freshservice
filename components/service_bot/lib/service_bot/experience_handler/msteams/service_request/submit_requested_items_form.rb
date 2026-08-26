# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      module ServiceRequest
        class SubmitRequestedItemsForm
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::ExperienceHandler::Msteams::ServiceRequest::Helper

          def initialize(params:)
            @params = params
          end

          def call
            if place_service_request_successful?
              send_confirmation_message
              response_view
            else
              error_view
            end
          end

          private

          def place_service_request_successful?
            item_access? && place_order.validator.valid? && place_order.execute
          end

          def place_order
            @_place_order ||= ServiceBot::Services::SrPlaceOrder.new(
              item: item,
              payload: @params.merge(payload),
              channel: :ms_teams,
              freddy_feedback: { trace_id: trace_id,  conversation_id: payload['conversation_id'] }
            )
          end

          def send_confirmation_message
            SidekiqWorker.enqueue(ticket_confirmation_async_worker, @params.merge(ticket_params))
          end

          def ticket_confirmation_async_worker
            ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmationWorker
          end

          def ticket_params
            { ticket_id: place_order.service_request.id, user_email: User.current.email, ext_conversation_id: payload['ext_conversation_id'], ext_conversation_type: payload['ext_conversation_type'] }
          end

          def error_view
            place_order.validator.valid? ? construct_invalid_request_response(message: I18n.t('answer_bot.ticket_create_failed')) : construct_mandatory_fields_error_response
          end

          def construct_mandatory_fields_error_response
            ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen.new(params: @params, errors: place_order.validator.errors).call
          end

          def construct_invalid_request_response(message:)
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :_error_card,
              template_params: {
                message: message
              }
            ).task_fetch_payload
          end

          def response_view
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :_simple_message_msteams,
              template_params: { message: I18n.t("answer_bot.templates.ticket_created"), width: 'small' }
            ).task_fetch_payload
          end
        end
      end
    end
  end
end
