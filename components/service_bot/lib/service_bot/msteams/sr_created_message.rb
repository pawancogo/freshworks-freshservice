# frozen_string_literal: true

module ServiceBot
  module Msteams
    class SrCreatedMessage
      include ServiceBot::Message::PayloadTypeResolver
      def initialize(params:)
        @params = params
      end

      def call
        post_context_switch_message if @params[:context_switch_message].present?
        notify_user
      end

      private

      def post_context_switch_message
        ServiceBot::Actions::PostMessage.new(payload: context_switch_message_payload).call
      end

      def context_switch_message_payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: (@params[:channel_context] || @params).merge(channel_type: 'MS_TEAMS'),
          template: :simple_message_msteams,
          template_params: { message: @params[:context_switch_message] }
        ).teams_channel_payload
      end

      def notify_user
        ServiceBot::Actions::PostMessage.new(payload: payload).call
      end

      def payload
        if Account.current.mee_msteams_streaming?
          @params[:channel_context] = (@params[:channel_context] || @params).merge(channel_type: 'MS_TEAMS')
          dm_or_streaming_payload(template: :msteams_ticket_confirmation_thread, template_params: { status: ticket_details.dig(:status, :name), due_by: ticket.due_by, subject: ticket_details.dig(:subject).truncate(25), ticket_link: ticket_details.dig(:ticket_link), human_display_id: ticket_details.dig(:human_display_id) })
        else
          ServiceBot::Actions::MessagePayloadFactory.new(
            context:  (@params[:channel_context] || @params).merge(channel_type: 'MS_TEAMS'),
            template: :msteams_ticket_confirmation_thread,
            template_params: { status: ticket_details.dig(:status, :name), due_by: ticket.due_by, subject: ticket_details.dig(:subject).truncate(25), ticket_link: ticket_details.dig(:ticket_link), human_display_id: ticket_details.dig(:human_display_id) }
          ).teams_dm_payload
        end
      end

      def ticket
        @_ticket ||= (@params[:ticket] || Account.current.tickets.find_by(display_id: @params[:ticket_display_id]))
      end

      def ticket_details
        @_ticket_details ||= ticket.as_blueprint(view: :service_bot_ticket_confirmation, options: { notify_to: User.current }).deep_symbolize_keys!
      end
    end
  end
end
