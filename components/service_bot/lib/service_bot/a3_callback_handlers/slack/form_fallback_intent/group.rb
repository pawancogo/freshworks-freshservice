# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class FormFallbackIntent
        class Group < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::AutoTicketCreationMethods
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def call
            post_form_fallback_response
            sync_response_to_ticket(bot: true, reply: message)
            generate_resolution_note
          end

          private

          def post_form_fallback_response
            if Account.current.slack_group_streaming?
              post_or_update_message(payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end
          end

          def generate_resolution_note
            ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote.new(@params).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :sr_partial_form_fill,
              template_params: template_params
            ).channel_payload
          end

          def template_params
            TemplateParams.new(params: @params).call
          end
        end
      end
    end
  end
end
