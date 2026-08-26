# frozen_string_literal: true

module ServiceBot
  module MessageDeliveredHandler
    class Notification
      THREADABLE_TYPE = {
        ticket: Helpdesk::Ticket
      }.with_indifferent_access

      def initialize(params:)
        @params = params
      end

      def call
        save_servicebot_notification_thread
      end

      private

      def save_servicebot_notification_thread
        ServicebotThread.create(
          user_id: reference_id[1],
          threadable: threadable,
          channel: @params[:channel_type].downcase,
          thread_id: thread_id,
          scope: "#{reference_id[4]}_scope"
        )
      end

      def thread_id
        @params.dig(:item, :ext_ch_msg_id)
      end

      def reference_id
        @_reference_id ||= @params.dig(:item, :reference_id).split(":")
      end

      def threadable
        THREADABLE_TYPE[reference_id[3]].find_by(display_id: reference_id[2])
      end
    end
  end
end
