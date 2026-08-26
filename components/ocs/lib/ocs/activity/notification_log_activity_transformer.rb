# frozen_string_literal: true
module Ocs
  module Activity
    module NotificationLogActivityTransformer
      include Constants

      def notification_log_create(activity)
        activity_properties = activity.dig(:content, :properties)
        notification_status = activity_properties.dig(:notification_status, :name).downcase
        activity_associations = activity.dig(:content, :associations)
        log_type = activity_properties.dig(:log_type) || 'group'
        return notification_log_agent_failed(activity) if log_type.eql?('agent') && notification_status.eql?('failed')
        agent_link = generate_link({
                                     type: :user,
                                     id: activity_associations.dig(:notifier, :id),
                                     name: activity_associations.dig(:notifier, :name)
                                   })
        blockage_info = activity.dig(:content, :event_info, :notification_blockage_info) if notification_status == 'blocked'
        # check if its for a stakeholder activity
        if activity_associations.dig(:notifier, :stakeholder)
          return notification_log_create_stakeholder(
            agent_link: agent_link, activity: activity, activity_properties: activity_properties,
            activity_associations: activity_associations, blockage_info: blockage_info)
        end
        return notification_log_create_message(agent_link: agent_link, activity: activity, activity_properties: activity_properties,
                                               activity_associations: activity_associations, blockage_info: blockage_info, log_type: log_type)
      end

      def notification_log_update(activity)
        activity_properties = activity.dig(:content, :properties)
        notification_status = activity_properties.dig(:notification_status, :name).downcase
        case notification_status
        when 'escalate'
          return notification_log_escalate(activity, activity_properties)
        when 'failed'
          return notification_log_failed(activity)
        when 'stopped'
          log_type = activity_properties.dig(:log_type) || 'group'
          activity_associations = activity.dig(:content, :associations)
          key = (log_type == 'group') ? 'ticket_activities.ocs.notification_log_update_stopped' : 'ticket_activities.ocs.notification_log_update_agent_stopped'
          options = {
            channel: I18n.t("ticket_activities.ocs.notification_channel.#{OCS_CHANNEL_TYPE_BY_ID[activity_properties.dig(:channel, :id)].to_s}"),
            agent: generate_link({
                                   type: :user,
                                   id: activity_associations.dig(:notifier, :id),
                                   name: activity_associations.dig(:notifier, :name)
                                 })
          }
          return I18n.t(key, **options)
        when 'acknowledge'
          return notification_log_acknowledge(activity, activity_properties)
        end
      end

      def notification_log_escalate(activity, activity_properties)
        activity_changes = activity.dig(:content, :changes)
        key = 'ticket_activities.ocs.notification_log_update_escalate'
        opts = {
          channel: I18n.t("ticket_activities.ocs.notification_channel.#{OCS_CHANNEL_TYPE_BY_ID[activity_properties.dig(:channel, :id)].to_s}"),
          level: activity_changes.dig(:shift, 1, :level)
        }
        key = key + '_first_response' if activity.dig(:content, :event_info, :first_response)
        I18n.t(key, **opts)
      end

      def get_group_ack_key
        'ticket_activities.ocs.notification_log_update_acknowledged'
      end

      def get_agent_ack_key
        'ticket_activities.ocs.notification_log_update_agent_acknowledged'
      end

      def get_acknowledgement_key(log_type)
        log_type.eql?('group') ? get_group_ack_key : get_agent_ack_key
      end

      def notification_log_acknowledge(activity, activity_properties)
        log_type = activity_properties.dig(:log_type) || 'group'
        activity_associations = activity.dig(:content, :associations)
        key = get_acknowledgement_key(log_type)
        opts = {
          channel: I18n.t("ticket_activities.ocs.notification_channel.#{OCS_CHANNEL_TYPE_BY_ID[activity_properties.dig(:channel, :id)].to_s}"),
          agent: generate_link({
            type: :user,
            id: activity_associations.dig(:notifier, :id),
            name: activity_associations.dig(:notifier, :name)
          })
        }
        key = key + '_first_response' if activity.dig(:content, :event_info, :first_response)
        I18n.t(key, **opts)
      end

      def notification_log_update_agent_blocked(activity)
        activity_properties = activity.dig(:content, :properties)
        log_type = activity_properties.dig(:log_type) || 'group'
        activity_associations = activity.dig(:content, :associations)
        notifier = activity_associations.dig(:notifier)
        agent_link = generate_link({
                                     type: :user,
                                     id: notifier.dig(:id),
                                     name: notifier.dig(:name)
                                   })
        blockage_info = activity.dig(:content, :event_info, :notification_blockage_info)
        notification_log_create_message(agent_link: agent_link, activity: activity, activity_properties: activity_properties,
                                        activity_associations: activity_associations, blockage_info: blockage_info, log_type: log_type)
      end

      def notification_log_agent_failed(activity)
        return notification_log_update_agent_blocked(activity) if activity.dig(:content, :event_info, :blocked_user)
        activity_associations = activity.dig(:content, :associations)
        activity_properties = activity.dig(:content, :properties)
        notifier = activity_associations.dig(:notifier)
        agent_link = generate_link({
                                     type: :user,
                                     id: notifier.dig(:id),
                                     name: notifier.dig(:name)
                                   })
        channel = activity_properties.dig(:channel, :id)
        error_message = activity.dig(:content, :event_info, :error_message)
        key = 'ticket_activities.ocs.notification_log_update_agent_failed'
        opts = {
          agent: agent_link,
          channel: I18n.t("ticket_activities.ocs.notification_channel.#{OCS_CHANNEL_TYPE_BY_ID[channel].to_s}")
        }
        opts[:agent_info] = get_agent_info(activity, activity_properties.dig(:channel, :id), activity_associations, :notifier)
        key = get_activity_key(opts[:agent_info], error_message, key)
        I18n.t(key, **opts)
      end

      def get_activity_key(agent_info, error_message, key)
        if error_message.eql?('missing_contact')
          key = key + '_missing_contact_info'
        elsif agent_info.present? && (error_message.eql?('invalid_contact'))
          key = key + '_invalid_contact_info'
        elsif error_message.eql?('notification_limit_exceeded')
          key = key + '_trial_limit_exceeded'
        elsif error_message.eql?('unsupported_region_for_sms')
          key = key + '_unsupported_sms_region'
        end
        key
      end

      def notification_log_failed(activity)
        activity_associations = activity.dig(:content, :associations)
        activity_properties = activity.dig(:content, :properties)
        agent_link = generate_link({
                                     type: :user,
                                     id: activity_associations.dig(:notifier, :id),
                                     name: activity_associations.dig(:notifier, :name)
                                   })
        agent_info = get_agent_info(activity, activity_properties.dig(:channel, :id), activity_associations, :notifier)
        log_type = activity_properties.dig(:log_type) || 'group'
        message = (log_type.eql?('group') ? 'notification_log_update_fail' : 'notification_log_update_agent_failed')
        message += '_unresponded' if 'unanswered_call'.eql?(activity.dig(:content, :event_info, :status_info))
        I18n.t("ticket_activities.ocs.#{message}", agent: agent_link,
                      channel: I18n.t("ticket_activities.ocs.notification_channel.#{OCS_CHANNEL_TYPE_BY_ID[activity.dig(:content, :properties, :channel, :id)].to_s}"), level: activity_properties.dig(:level), agent_info: agent_info)
      end

      def get_agent_create_message_key(activity_properties)
        level = activity_properties.dig(:level)
        (level.to_i > 1) ? 'notification_log_create_agent_responder_repeat' : 'notification_log_create_agent_responder'
      end

      def get_group_create_message_key
        'notification_log_create'
      end

      def notification_log_create_message(agent_link:, activity:, activity_properties:, activity_associations:, blockage_info:, log_type:)
        # If notifications are blocked, construct activity depicting the blockage time, default threshold of channel etc.
        channel_id = activity_properties.dig(:channel, :id)
        channel_key = OCS_CHANNEL_TYPE_BY_ID[channel_id].to_s
        channel_name = I18n.t("ticket_activities.ocs.notification_channel.#{channel_key}")
        level = activity_properties.dig(:level) || activity.dig(:content, :properties, :level)
        agent_info = get_agent_info(activity, channel_id, activity_associations, :notifier)

        return blocked_notification_message(blockage_info, log_type, agent_info, agent_link, channel_name, level) if blockage_info

        key = (log_type == 'agent') ? get_agent_create_message_key(activity_properties) : get_group_create_message_key
        I18n.t("ticket_activities.ocs.#{key}",
                      agent_info: agent_info,
                      agent: agent_link,
                      channel: channel_name,
                      status: activity_properties.dig(:notification_status, :name).downcase, level: level)
      end

      def blocked_notification_message(blockage_info, log_type, agent_info, agent_link, channel_name, level)
        reason_name = blockage_info.dig("reason", "name")&.downcase&.to_sym
        if OCS_NOTIFICATION_BLOCK_REASON_BY_NAME.key?(reason_name)
          key = (log_type == 'group') ? 'notification_log_create_blocked_whatsapp_fup_limit' : 'notification_log_create_agent_blocked_whatsapp_fup_limit'
          return I18n.t("ticket_activities.ocs.#{key}",
                        agent_info: agent_info,
                        agent: agent_link,
                        channel: channel_name,
                        level: level)
        end

        key = (log_type == 'group') ? 'notification_log_create_blocked' : 'notification_log_create_agent_blocked'
        I18n.t("ticket_activities.ocs.#{key}",
               agent_info: agent_info,
               agent: agent_link,
               level: level,
               channel: channel_name,
               limit: blockage_info["default_threshold"],
               resume_after: blockage_info["mins_until_unblock"])
      end

      def notification_log_create_stakeholder(agent_link:, activity:, activity_properties:, activity_associations:, blockage_info:)
        # If notifications are blocked, construct activity depicting the blockage time, default threshold of channel etc.
        if blockage_info
          return I18n.t('ticket_activities.ocs.notification_log_create_blocked_stakeholder',
                        agent_info: get_agent_info(activity, activity_properties.dig(:channel, :id), activity_associations, :notifier),
                        agent: agent_link,
                        channel: I18n.t("ticket_activities.ocs.notification_channel.#{OCS_CHANNEL_TYPE_BY_ID[activity_properties.dig(:channel, :id)].to_s}"),
                        limit: blockage_info["default_threshold"],
                        resume_after: blockage_info["mins_until_unblock"])
        else
          return I18n.t('ticket_activities.ocs.notification_log_create_stakeholder', agent_info: get_agent_info(activity, activity_properties.dig(:channel, :id), activity_associations, :notifier),
                        agent: agent_link, channel: I18n.t("ticket_activities.ocs.notification_channel.#{OCS_CHANNEL_TYPE_BY_ID[activity_properties.dig(:channel, :id)].to_s}"))
        end
      end
    end
  end
end
