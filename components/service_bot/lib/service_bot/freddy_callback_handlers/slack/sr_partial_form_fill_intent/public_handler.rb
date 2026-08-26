# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      module SrPartialFormFillIntent
        class PublicHandler
          include ServiceBot::FreddyCallbackHandlers::Slack::Common
          include ServiceBot::Message::Slack::AutoTicketCreationMethods
          include ServiceBot::Message::Slack::StreamingMessageHandler
          def initialize(params:)
            @params = params
          end

          def call
            post_form_fill_response
            sync_response_to_ticket(bot: true, reply: template_params[:display_message])
            generate_resolution_note
          end

          private

          def post_form_fill_response
            if Account.current.slack_group_streaming?
              post_or_update_message(post_form_fill_payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: post_form_fill_payload).call
            end
          end

          def post_form_fill_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
              template: :sr_partial_form_fill,
              template_params: template_params.merge(va_auto_incident_creation_enabled: va_auto_incident_creation_enabled? && auto_ticket.present?, video_call_link: get_live_help_url, room_name: get_video_link_text)
            ).channel_payload
          end

          def template_params
            @_template_params ||= ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::TemplateParams.new(params: @params).call
          end

          def generate_resolution_note
            ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote.new(@params).call
          end

          def get_video_link_text
            return unless Account.current.mee_agent_live_handover?
            handover_config = Config.agent_handover_links&.config || {}
            channel = @params[:channel_context][:channel_type].to_sym
            handover_config.dig(channel, :video_link_text)
          end
        end
      end
    end
  end
end
