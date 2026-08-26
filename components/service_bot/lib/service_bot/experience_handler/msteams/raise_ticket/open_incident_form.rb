# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module RaiseTicket
        class OpenIncidentForm
          include ServiceBot::Helpers::TranslationsHelper
          include ServiceBot::WorkspaceHelper
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

          def initialize(params:)
            @params = params
            @account = Account.current
            set_current_workspace
          end

          def call
            conv_summary_from_freddy
            send_freddy_feedback
            complex_form? ? raise_incident_in_portal : raise_incident_in_teams
          end

          private

          def raise_incident_in_portal
            ServiceBot::ExperienceHandler::Msteams::RaiseTicket::ComplexForm.new(params: @params).call
          end

          def raise_incident_in_teams
            ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams.new(params: @params).call
          end

          def complex_form?
            @account.complex_incident_form?(channel: :msteams, tenant_id: @params.dig(:action_block, :payload, :channel, :channelUniqueId))
          end

          def send_freddy_feedback
            return if chat_ai_agent_deployed_in_account_level?
            ServiceBot::Freddy::Feedback.new(trace_id: payload['trace_id'],
                                             property: :click_raise_ticket,
                                             params: freddy_feedback).call
          end

          def freddy_feedback
            { trace_id: payload['trace_id'], is_helpful: payload['is_helpful'], conversation_id: payload['conversation_id'] }
          end

          # Same flow as ServiceBot::ExperienceHandler::Portal::RaiseTicket#conv_summary_from_freddy:
          # request prefilled incident summary so Freddy can populate Redis before RaiseTicketInTeams polls it.
          def conv_summary_from_freddy
            return if chat_ai_agent_deployed_in_account_level?
            return unless payload['action_id'].eql?("FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET")
            ServiceBot::Freddy::ConvSummary.new( params: @params.merge(conversation_id: payload['conversation_id']) ).call
          end
        end
      end
    end
  end
end
