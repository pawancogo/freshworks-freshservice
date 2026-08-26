# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module RaiseTicket
        class OpenIncidentWorkspaceForm
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::WorkspaceHelper
          include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

          def initialize(params:)
            @params = params
            @account = Account.current
            set_current_workspace
          end

          def call
            show_workspace_form? ? workspace_selection_form : open_ticket_form
          end

          private

          def show_workspace_form?
            @account.multi_workspace_mode? && workspace_field_visible? && !complex_form?
          end

          def workspace_selection_form
            conv_summary_from_freddy
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :incident_workspace_selection_form,
              template_params: template_params
            ).task_fetch_payload
          end

          def choices
            WorkspaceBlueprint.render_as_hash(Workspace.get_workspaces([], false, WorkspaceStrategies::Helpers::ServiceBot.fetch('show_only_active?')), view: :choices)
          end

          def open_ticket_form
            ServiceBot::ExperienceHandler::Msteams::RaiseTicket::OpenIncidentForm.new(params: @params).call
          end

          def scope
            @params[:action_block][:scope].eql?('personal') ? 'DM' : 'GROUP'
          end

          def template_params
            {
              choices: choices,
              scope: scope,
              workspace_label: workspace_label,
              account_id: @account.id,
              trace_id: payload['trace_id'],
              is_helpful: payload['is_helpful'],
              ask_feedback: payload['ask_feedback'],
              conversation_id: payload['conversation_id'],
              description: payload['description'],
              ext_conversation_id: @params.dig(:action_block, :payload, :conversation, :id),
              ext_conversation_type: @params.dig(:action_block, :payload, :conversation, :conversationType)
            }
          end

          def workspace_field_visible?
            (User.current.agent? || @account.ticket_fields_from_cache.any? do |field|
              field.field_type == 'default_workspace' && field.visible_in_portal? && field.editable_in_portal?
            end) && (Workspace.fetch_accessible_workspace_ids.length >= 2)
          end

          def complex_form?
            @account.complex_incident_form?(channel: :msteams, tenant_id: @params.dig(:action_block, :payload, :channel, :channelUniqueId))
          end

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
