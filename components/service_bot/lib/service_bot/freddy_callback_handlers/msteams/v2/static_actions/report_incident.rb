# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module V2
        module StaticActions
          class ReportIncident
            include ServiceBot::Message::Scope
            include ServiceBot::Message::PayloadTypeResolver

            def initialize(params:)
              @params = params
            end

            def call
              conv_summary_from_freddy
              ServiceBot::Actions::PostMessage.new(payload: report_incident_payload).call
            end

            private

            def report_incident_payload
              group_scope? ? report_incident.teams_channel_payload : payload
            end

            def payload
              if Account.current.mee_msteams_streaming?
                dm_or_streaming_payload(template: :simple_message_msteams, template_params: template_params)
              else
                report_incident.teams_dm_payload
              end
            end

            def template_params
              {
                message: I18n.t('answer_bot.report_incident_default'),
                action_id: "FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_#{scope}",
                show_button: true,
                button_name: I18n.t('answer_bot.templates.raise_a_ticket'),
                is_helpful: true,
                description: @params[:query_text],
                channel_unique_id: @params[:channel_unique_id],
                conversation_id: @params[:conversation_id]
              }
            end

            def report_incident
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :simple_message_msteams,
                template_params: template_params
              )
            end

            def conv_summary_from_freddy
              ServiceBot::Freddy::ConvSummary.new( params: @params ).call
            end
          end
        end
      end
    end
  end
end
