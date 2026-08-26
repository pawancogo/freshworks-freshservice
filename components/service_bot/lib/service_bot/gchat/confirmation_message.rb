# frozen_string_literal: true

module ServiceBot
  module Gchat
    class ConfirmationMessage
      def initialize(payload:)
        @payload = payload
      end

      def call
        set_current_user
        ServiceBot::Actions::PostMessage.new(payload: dm_confirmation_payload).call
      end

      private

      def dm_confirmation_payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: dm_context,
          template: :gchat_ticket_confirmation_thread,
          template_params: notify_params
        ).dm_payload
      end

      def notify_params
        ticket_data.slice(:ticket_link, :human_display_id, :subject, :status, :due_by).merge(
          assigned_to: ticket.responder&.name,
          created_on: format_created_on(ticket.created_at)
        )
      end

      def dm_context
        {
          user_email: @payload[:user_email],
          channel_type: 'GCHAT',
          reference_id: ServiceBot.thread_unique_ref_id(ticket.requester_id, ticket.display_id, 'ticket', 'dm')
        }
      end

      def ticket_data
        @_ticket_data ||= ticket.as_blueprint(
          view: :service_bot_ticket_confirmation,
          options: { notify_to: user }
        ).deep_symbolize_keys!
      end

      def ticket
        @_ticket ||= Account.current.tickets.find_by(id: @payload[:ticket_id])
      end

      def user
        @_user ||= Account.current.users.find_by(email: @payload[:user_email])
      end

      def set_current_user
        user.make_current
      end

      def format_created_on(created_at)
        return nil unless created_at
        date_format = (Date.current.year == created_at.year) ? '%a, %d %b' : '%a, %d %b, %y'
        "#{created_at.strftime(date_format)} at #{created_at.strftime('%l:%M %p').strip}"
      end
    end
  end
end
