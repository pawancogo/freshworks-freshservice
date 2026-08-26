# frozen_string_literal: true
# Channel specific notifications are invoked from here
module ServiceBot
  module Notifications
    module Approval
      # send notifications during update only when
      # (a) user_id is changed or
      # (b) approval_status is changed from cancelled state to requested state
      # check model_changes is blank for reminder

      NOTIFICATION_BY_MODULE = {
        'Helpdesk::Ticket' => :sr_approval,
        'Itil::Change' => :change_approval
      }

      include ServiceBot::Notifications::CommonNotificationMethods
      def self.included(base)
        base.send :after_commit, :notify_channels, on: [:create, :update]
      end

      private

      def notify_channels?
        return false unless model_changes.blank? || model_changed?(:user_id) || rerequested?
        true
      end

      def notify_channels
        return unless notify_channels?
        run_through_channels(config_name: config_name, notify_to: member, options: { type: :approval_notification }) if valid_approver?(member)
        run_through_channels(config_name: config_name, notify_to: delegatee, options: { type: :approval_notification }) if delegatee && valid_approver?(delegatee)
      rescue => e
        Rails.logger.error("Approval Notify Channel Error: #{e.message}")
      end

      def config_name
        @_config_name ||= NOTIFICATION_BY_MODULE[approvable_type]
      end

      def valid_approver?(user_obj)
        user_obj&.has_email?
      end

      def module_options(config_name, notify_to)
        { approver_id: notify_to.id }
      end

      def notification_configured?(channel:, notify_to:, config_name:)
        VirtualAgentConfig.supported?(
          channel: channel,
          config_type: :notifications,
          user: notify_to,
          config_name: config_name )
      end
    end
  end
end
