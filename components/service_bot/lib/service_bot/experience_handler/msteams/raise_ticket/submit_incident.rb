# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module RaiseTicket
        class SubmitIncident
          include ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::WorkspaceHelper

          def initialize(params:)
            @params = params
            @account = Account.current
            @user = User.current
            @channel_type = 'MS_TEAMS'
            set_current_workspace
          end

          def call
            if create_incident
              send_ticket_created_confirmation_message
            else
              error_view
            end
          end

          def create_incident
            raise_incident.valid? && raise_incident.execute
          end

          def raise_incident
            @_raise_incident ||= ServiceBot::Services::RaiseIncident.new(
              payload: payload_with_conversation_history,
              channel: :ms_teams,
              freddy_feedback: freddy_feedback
            )
          end

          def payload_with_conversation_history
            updated_payload = payload.merge(description: "#{payload['description']}#{rendered_conversation_history}")
            updated_payload[:attachments] = fs_attachments.values if Account.current.mee_multi_modal_support?
            updated_payload
          end

          def freddy_feedback
            { trace_id: payload['trace_id'], is_helpful: payload['is_helpful'],  conversation_id: payload['conversation_id'] }
          end

          def send_ticket_created_confirmation_message
            SidekiqWorker.enqueue(ticket_confirmation_async_worker, @params.merge(ticket_params))
          end

          def ticket_params
            { message: I18n.t("answer_bot.ticket_created"), ticket_id: raise_incident.incident_ticket.id, user_id: User.current.id }
          end

          def ticket_confirmation_async_worker
            ServiceBot::ExperienceHandler::Msteams::TicketConfirmationMessageWorker
          end

          def error_view
            raise_incident.valid? ? ticket_creation_failed : construct_mandatory_fields_error_response
          end

          def construct_mandatory_fields_error_response
            ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams.new(
              params: @params,
              errors: raise_incident.all_errors
            ).call
          end

          def ticket_creation_failed
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :_error_card,
              template_params: {
                message: I18n.t('answer_bot.ticket_create_failed')
              }
            ).task_fetch_payload
          end

          def conversation_id
            payload['conversation_id']
          end

          def channel_unique_id
            @params.dig("action_block", "payload", "channel", "channelUniqueId")
          end
        end
      end
    end
  end
end
