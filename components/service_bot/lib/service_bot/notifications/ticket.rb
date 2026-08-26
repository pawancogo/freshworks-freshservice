# frozen_string_literal: true
# Channel specific notifications are invoked from here
module ServiceBot
  module Notifications
    module Ticket
      include ServiceBot::Notifications::CommonNotificationMethods
      def self.included(base)
        base.send :after_commit, :notify_channels, :notify_agent_groups, on: [:create, :update]
      end

      private

      def notify_channels?
        interested_properties? && ServiceBot::VaNotification.enabled?(account.id)
      end

      def interested_properties?
        (model_changed?(:status) || model_changed?(:priority) || model_changed?(:responder_id) || model_changed?(:group_id))
      end

      def notify_channels
        return unless notify_channels?
        run_through_channels(**ticket_status_change_config) if send_resolved_notification?
        if send_responder_notification?
          run_through_channels(**ticket_assigned_config)
        elsif send_update_notification?
          run_through_channels(**ticket_status_or_priority_changed_config)
        end
      rescue => e
        Rails.logger.error("Ticket Notify Channel Error: #{e.message}")
      end

      def notify_agent_groups
        return unless notify_channels?
        if send_group_assigned_notification?
          run_through_channels(**ticket_group_updated_config)
        elsif send_update_group_notification?
          run_through_channels(**ticket_status_or_priority_changed_config(group_notify: true))
        end
      rescue => e
        Rails.logger.error("Ticket Notify Agent Groups Channel Error: #{e.message}")
      end

      def ticket_status_change_config
        { config_name: :ticket_status_change, notify_to: requester, options: { type: :requester_notification }}
      end

      def ticket_assigned_config
        { config_name: :ticket_assigned, notify_to: responder_obj, options: { type: :agent_notification}}
      end

      def ticket_status_or_priority_changed_config(group_notify: false)
        { config_name: :ticket_status_or_priority_changed, notify_to: responder_obj, options: { type: :agent_notification, group_notify: group_notify }}
      end

      def ticket_group_updated_config
        { config_name: :group_updated, notify_to: responder_obj, options: { type: :agent_notification, group_notify: true }}
      end

      # Requester will be notified in channel when ticket status marked as resolved or closed.
      def send_resolved_notification?
        model_changed?(:status) &&
        ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(status) &&
        requester_has_email?
      end

      # Assigned agent will be notified in channel when updated by other agents or workflow
      def send_responder_notification?
        model_changed?(:responder_id) && different_actor?(responder_id)
      end

      # Agent will be notified when ticket properties [status , priority] updated
      def send_update_notification?
        different_actor?(responder_id) && (model_changed?(:status) || model_changed?(:priority))
      end

      # Agent groups will be notified when ticket properties [status , priority] updated
      def send_update_group_notification?
        group.present? && (model_changed?(:status) || model_changed?(:priority))
      end

      # Agent groups will be notified only when group assigned and agent unassigned
      def send_group_assigned_notification?
        group.present? && model_changed?(:group_id) && responder_id.nil?
      end

      # Responder should not be same as event_performer
      def different_actor?(agent_id)
        return false unless agent_id
        return true unless User.current # actions performed by dispatcher or workflow
        User.current.id != agent_id
      end

      def module_options(config_name, notify_to)
        return { } unless config_name.eql?(:ticket_status_or_priority_changed)
        {
          event_performer: current_user_name,
          properties: {
              status: @model_changes.dig(:status),
              priority: @model_changes.dig(:priority)
            }
        }
      end

      def current_user_name
        User.current ? User.current.first_name(strip: true) : Account.current.system_user_from_cache.first_name(strip: true)
      end

      def responder_obj
        Account.current.users.find_by(id: responder_id)
      end
    end
  end
end
