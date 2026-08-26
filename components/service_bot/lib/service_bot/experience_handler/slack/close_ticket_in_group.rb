# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      class CloseTicketInGroup
        include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
        include Redis::OthersRedis

        def initialize(params:)
          @params = params.with_indifferent_access
        end

        def call
          return show_message(I18n.t('answer_bot.templates.ticket_update_access_denied')) unless can_close_ticket?
          return show_message(I18n.t('answer_bot.slack.ticket_already_closed')) if ticket_already_closed?
          process_ticket_closure
        end

        private

        def process_ticket_closure
          ServiceBot::Services::SaveResolutionNotes.new(ticket).call
          return show_message(I18n.t('answer_bot.slack.ticket_close_failed')) unless close_ticket
          post_closure_notifications
          show_message(I18n.t('answer_bot.slack.ticket_successfully_closed'))
        end

        def post_closure_notifications
          add_checkmark_emoji_to_thread
          post_closure_message_to_channel
          send_feedback_to_freddy if article_context?
        end

        def can_close_ticket?
          return false unless User.current && ticket
          User.current.can_edit_ticket?(ticket)
        end

        def ticket_already_closed?
          ticket.closed? || ticket.resolved?
        end

        def ticket_id
          button_action_value['ticket_id']
        end

        def ticket
          @_ticket ||= Account.current.tickets.find_by(display_id: ticket_id)
        end

        def close_ticket
          ticket.update!(status: ::Ticket::TicketField::TicketStatus::CLOSED)
          true
        rescue => e
          Rails.logger.error("Failed to close ticket #{ticket_id}: #{e.message}")
          false
        end

        def send_feedback_to_freddy
          return if trace_id.blank? || conversation_id.blank?
          ServiceBot::Freddy::Feedback.new(
            trace_id: trace_id,
            params: feedback_params,
            property: :solution_suggestions_feedback
          ).call
        end

        def trace_id
          button_action_value['trace_id']
        end

        def conversation_id
          button_action_value['conversation_id']
        end

        def article_context?
          button_action_value['article_context'] == true
        end

        def feedback_params
          {
            event_source: ServiceBot::EVENT_SOURCE[:slack],
            is_helpful: true,
            conversation_id: conversation_id
          }
        end

        def add_checkmark_emoji_to_thread
          ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: @params, emoji_name: 'white_check_mark').call
        rescue => e
          Rails.logger.error("Failed to add checkmark emoji to thread for ticket #{ticket_id}: #{e.message}")
        end

        def post_closure_message_to_channel
          ServiceBot::Actions::PostMessage.new(payload: closure_message_payload).call
        end

        def closure_message_payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: channel_context,
            template: :simple_message,
            template_params: { message: I18n.t('answer_bot.slack.ticket_closure_message') }
          ).channel_payload
        end

        def channel_context
          {
            channel_type: 'slack',
            channel_thread_id: button_action_value['parent_thread_id'] || parent_message_ts,
            realm_workspace_id: button_action_value['channel_unique_id'] || workspace_id,
            group_id: button_action_value['group_id'] || channel_group_id,
            user_email: @params['user_email'] || @params.dig(:app_users, 0, :profile, :profile_unique_id),
            dm_thread_id: nil
          }
        end

        def channel_group_id
          @params[:group_id] || @params.dig(:client, :group_id) || channel_id.to_s
        end

        def workspace_id
          @params.dig('client', 'channel_unique_id') || @params.dig(:client, :channel_unique_id)
        end

        def show_message(message)
          {
            "type": 'VIEW_UPDATE',
            "view": SlackBlockKitBuilder.new(
              template: :simple_message_modal,
              params: {
                title: 'Close Ticket',
                message: message
              }
            ).render
          }
        end
      end
    end
  end
end
