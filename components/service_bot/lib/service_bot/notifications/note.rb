# frozen_string_literal: true
# Channel specific notifications are invoked from here
module ServiceBot
  module Notifications
    module Note
      include ServiceBot::Notifications::CommonNotificationMethods
      def self.included(base)
        base.send :after_commit, :notify_channels, on: :create
      end

      def notify_requesters_in_channels
        # handled only for reply notifications
        notify_channels? && send_requester_notification? && run_through_channels(**requester_notification_config)
      end

      def truncated_translated_body
        translated_body.truncate(ServiceBot::Constants::TRUNCATED_TEXT_SIZE)
      end

      private

      def notify_channels?
        interested_properties? && ServiceBot::VaNotification.enabled?(account.id)
      end

      def interested_properties?
        notable_type.eql?('Helpdesk::Ticket') && user && (note? || email? || document?)
      end

      def notify_channels
        return unless notify_channels?
        return if contextual_collab_note?
        run_through_channels(**requester_notification_config) if notify_requesters?
        run_through_channels(**agent_notification_config) if send_agent_notification?
        run_through_channels(**agent_notification_config(group_notify: true)) if send_agent_group_notification?
      rescue => e
        Rails.logger.error("Note Notify Channel Error: #{e.message}")
      end

      def notify_requesters?
        return false if translation_in_progress

        send_requester_notification? && !private_note? # Allowing only reply and public note notification to requester's (Slack/MS-Teams)
      end

      # notifications triggered to ticket's requester
      def requester_notification_config
        {
         config_name: note_config,
         notify_to: notable.requester,
         options: { type: :requester_notification }
        }
      end

      def agent_notification_config(group_notify: false)
        {
         config_name: note_config,
         notify_to: notable.responder,
         options: { type: :agent_notification, group_notify: group_notify}
        }
      end

      def note_config
        note? ? :ticket_note : :ticket_reply
      end

      def send_requester_notification?
        !notable.deleted && (user_id != notable.requester_id) && notable.requester_has_email?
      end

      def send_agent_notification?
        notable.responder_id && (user_id != notable.responder_id)
      end

      # Agent groups will be notified when note/reply added
      def send_agent_group_notification?
        notable.group.present?
      end

      def module_options(config_name, notify_to)
        { user_id: notify_to&.id }
      end
    end
  end
end
