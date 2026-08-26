# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class KnowledgeSourceIntent
        class Group < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::AutoTicketCreationMethods
          include ServiceBot::Message::Slack::StreamingMessageHandler

          def call
            post_knowledge_source_message_in_channel
            sync_response_to_ticket(bot: true, reply: reply_text)
            generate_resolution_note
          end

          private

          def post_knowledge_source_message_in_channel
            if Account.current.slack_group_streaming?
              post_or_update_message(knowledge_source_payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: knowledge_source_payload).call
            end
          end

          def knowledge_source_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :knowledge_source_message,
              template_params: payload
            ).channel_payload.merge(options: ServiceBot.prevent_unfurl)
          end

          def payload
            @_payload ||= ServiceBot::Services::A3::KnowledgeSourcePayload.new(params: @params).payload
          end

          def reply_text
            formatter = ServiceBot::Services::TicketReplyFormatter.new
            formatter.add_formatted_content(payload[:message].to_s)
            if Account.current.virtual_agent_v3? && payload[:sources].present?
              formatter.add_heading(I18n.t('answer_bot.templates.view_sources'))
              Array(payload[:sources]).each do |src|
                url = src[:url].to_s
                title = src[:title].to_s
                next if url.blank?
                formatter.add_paragraph("📖 <a href=\"#{ERB::Util.html_escape(url)}\">#{ERB::Util.html_escape(title)}</a>")
              end
            end

            formatter.to_html
          end

          def generate_resolution_note
            ServiceBot::ExperienceHandler::Slack::GenerateResolutionNote.new(@params).call
          end
        end
      end
    end
  end
end
