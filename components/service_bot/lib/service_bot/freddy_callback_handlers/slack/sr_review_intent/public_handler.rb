# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      module SrReviewIntent
        class PublicHandler
          include ServiceBot::FreddyCallbackHandlers::SrReviewHelper
          include ServiceBot::Message::Slack::AutoTicketCreationMethods
          include ServiceBot::Message::Slack::StreamingMessageHandler
          def initialize(params:)
            @params = params
            @account = Account.current
          end

          def call
            post_sr_review
            generate_resolution_note
            sync_response_to_ticket(bot: true, reply: reply_text)
          end

          private

          def post_sr_review
            if @account.slack_group_streaming?
              post_or_update_message(payload)
            else
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @account.slack_group_streaming? ? channel_context : @params[:channel_context],
              template: :sr_review,
              template_params: template_params
            ).channel_payload
          end

          def reply_text
            formatter = ServiceBot::Services::TicketReplyFormatter.new

            if template_params[:has_fields]
              review_message = ServiceBot::ViewHelper.random_description('integrations.slack_template.sr_review', item_name: template_params[:item_name])
              formatter.add_heading(review_message)

              formatter.add_field_map(template_params[:label_value_map]) if template_params[:label_value_map].present?
            else
              confirmation_message = I18n.t('integrations.slack_template.sr_confirmation', item_name: template_params[:item_name])
              formatter.add_heading(confirmation_message)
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
