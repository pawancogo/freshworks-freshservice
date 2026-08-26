# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module RaiseTicket
        class RaiseTicketInTeams
          include ServiceBot::ExperienceHandler::Helper::IncidentSummaryStore
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::WorkspaceHelper
          include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

          def initialize(params:, errors: nil)
            @params = params
            @errors = errors
            @account = Account.current
            @user = User.current
          end

          def call
            incident_form
          end

          def incident_form
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :incident_form_ms,
              template_params: values.deep_symbolize_keys!
            ).task_fetch_payload
          end

          def values
            {
              form_data: ServiceBot::Services::IncidentFormHandler.new(@params.deep_merge(teamsPayload: payload.merge(transformed_params), v2_flow: true), @errors).build,
              meta: {
                account_id: @account.id,
                trace_id: payload['trace_id'],
                is_helpful: payload['is_helpful'],
                ask_feedback: payload['ask_feedback'],
                scope: scope,
                conversation_id: payload['conversation_id'],
                channel_unique_id: payload['channel_unique_id'],
                workspace_id: workspace.try(:display_id),
                workspace_name: workspace.try(:name),
                workspace_label: workspace_label,
                query_text: payload['description'],
                ext_conversation_id: payload['ext_conversation_id'] || @params.dig(:action_block, :payload, :conversation, :id),
                ext_conversation_type: payload['ext_conversation_type'] || @params.dig(:action_block, :payload, :conversation, :conversationType)
              },
              ai_warning_message: transformed_params[:ai_warning_message],
              attachment_warning: transformed_params[:attachment_warning]
            }
          end

          def transformed_params
            {
              requester: (payload['requester'].presence || User.current.email),
              description: payload['description']
            }.deep_merge(prefilled_form_params) { |_, old_val, new_val| new_val.presence || old_val }
          end

          def scope
            @params[:action_block][:scope].eql?('personal') ? 'DM' : 'GROUP'
          end

          def workspace
            Workspace.current if payload['workspace_id']
          end

          def conversation_id
            (payload || {})[:conversation_id]
          end

          def prefilled_form_params
            return {} unless @account.va_summarize_enabled? || chat_ai_agent_deployed_in_account_level?
            wait_for_incident_form_fields do |success|
              if success
                messages_with_warnings
              else
                { ai_warning_message: I18n.t('integrations.service_bot.warnings.prefilled_forms_warning') }
              end
            end
          end

          def messages_with_warnings
            {
              description: messages["conversation_summary"],
              subject: messages["subject"]
            }.tap do |hash|
              hash[:attachment_warning] = I18n.t('answer_bot.templates.attachment_size_warning', channel: 'Microsoft Teams') if Account.current.mee_multi_modal_support?
            end
          end
        end
      end
    end
  end
end
