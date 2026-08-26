# frozen_string_literal: true

module Ocs
  module ActivityTransformer
    include Activity::Helper
    include Ocs::Activity::NotificationLogActivityTransformer
    private

    def ocs_activity_transformer(activity)
      system_actor = Account.current.system_user_from_cache unless activity.dig(:actor, :type).eql?(Enrichment::Constant::USER_TYPE) # doing this so that hyperlink is generated for SYSTEM actor
      actor = {
          id: system_actor ? system_actor.id : activity.dig(:actor, :id).to_i,
          name: activity.dig(:content, :actor_name)
          }
      payload_type = activity.dig(:payload_type)
      return if 'agent'.eql?(activity.dig(:content, :properties, :cycle_type)) &&
        !'notification_cycle_update'.eql?(payload_type)
      content = safe_send(payload_type, activity)
      {content: content, actor: actor}
    end

    # private_constant(:OCS_PAYLOAD_TYPES, :OCS_CHANNEL_TYPE_BY_NAME, :OCS_CHANNEL_TYPE_BY_ID, :OCS_NOTIFICATION_STATUS_BY_NAME)
    def notification_cycle_create(activity)
      activity_associations = activity.dig(:content, :associations)
      escalation_policy_link = generate_escalation_policy_link(activity_associations)
      shift_link = generate_shift_link(activity_associations)
      I18n.t('ticket_activities.ocs.notification_cycle_create_for_ep', escalation_policy: escalation_policy_link, shift: shift_link)
    end

    def notification_cycle_update(activity)
      return if 'agent'.eql?(activity.dig(:content, :properties, :cycle_type)) &&
        !activity.dig(:content, :properties, :notification_status, :name).casecmp('completed').zero?
      if notification_cycle_update_as_ep_ended?(activity.dig(:content, :changes))
        notification_cycle_update_as_ep_ended(activity)
      else
        activity_properties = activity.dig(:content, :properties)
        activity_changes = activity.dig(:content, :changes)

        if activity_changes.dig(:shift) && activity_changes.dig(:shift, 1)
          return activity_changes.dig(:shift, 0).blank? ? notification_cycle_create(activity) : notification_cycle_escalate(activity)
        end
        safe_send("notification_cycle_#{activity_properties.dig(:notification_status, :name).downcase}", activity)
      end
    end

    def notification_cycle_update_as_ep_ended?(changes)
      # {"shift"=>[{"id"=>129, "name"=>"Test Shift"}, nil]}
      shift = changes['shift']
      shift&.first.present? && shift.last.nil?
    end

    def notification_cycle_update_as_ep_ended(activity)
      activity_associations = activity.dig(:content, :associations)
      escalation_policy_link = generate_escalation_policy_link(activity_associations)
      shift_link = generate_shift_link(activity_associations)
      I18n.t('ticket_activities.ocs.notification_cycle_update_as_ep_ended', escalation_policy: escalation_policy_link, shift: shift_link)
    end

    def notification_cycle_destroy(activity)
      current_status = activity.dig(:content, :properties, :notification_status, :id)
      previous_status = activity.dig(:content, :changes, :notification_status, 0, :id)
      I18n.t('ticket_activities.ocs.notification_cycle_destroy') \
        if notification_stopped?(current_status) && notification_open?(previous_status)
    end

    def notification_cycle_acknowledge(activity)
      activity_properties = activity.dig(:content, :properties)
      notification_channel = activity.dig(:content, :event_info, :notification_channel)
      I18n.t('ticket_activities.ocs.notification_cycle_update_acknowledged', action: activity_properties.dig(:notification_status, :name).downcase,
        channel: I18n.t("ticket_activities.ocs.notification_channel.#{OCS_CHANNEL_TYPE_BY_ID[notification_channel.dig(:id)].to_s}")) if notification_channel.dig(:id).eql?(OCS_CHANNEL_TYPE_BY_NAME[:web])
    end

    def notification_cycle_escalate(activity)
      activity_associations = activity.dig(:content, :associations)
      activity_changes = activity.dig(:content, :changes)
      I18n.t('ticket_activities.ocs.notification_cycle_update_escalate', curr_level:activity_changes.dig(:shift, 0, :level), next_level: activity_changes.dig(:shift, 1, :level),
      escalation_policy: generate_escalation_policy_link(activity_associations), shift: generate_shift_link(activity_associations))
    end

    def notification_cycle_agent_cycle_completed(activity)
      agent = activity.dig(:content, :associations, :performer)
      agent_link = generate_link({
                            type: :user,
                            id: agent.dig(:id),
                            name: agent.dig(:name)
                                 })

      options = {agent: agent_link}
      I18n.t('ticket_activities.ocs.responder_cycle_update_agent_complete', **options)
    end

    def notification_cycle_completed(activity)
      return notification_cycle_agent_cycle_completed(activity) if 'agent'.eql?(activity.dig(:content, :properties, :cycle_type))
      activity_associations = activity.dig(:content, :associations)
      I18n.t('ticket_activities.ocs.notification_cycle_update_complete', schedule: generate_schedule_link(activity_associations))
    end

    def notification_cycle_stopped(activity)
      I18n.t('ticket_activities.ocs.notification_cycle_update_stop') if activity.dig(:content, :event_info, :notification_channel, :id).eql?(OCS_CHANNEL_TYPE_BY_NAME[:web])
    end

    def notification_cycle_failed(activity)
      activity_associations = activity.dig(:content, :associations)
      agent_link = generate_link({
        type: :user,
        id: activity_associations.dig(:performer, :id),
        name: activity_associations.dig(:performer, :name)
      })
      channel = activity.dig(:content, :event_info, :notification_channel, :id)
      agent_info = get_agent_info(activity, channel, activity_associations, :performer)
      error_message = activity.dig(:content, :event_info, :error_message)
      key = 'ticket_activities.ocs.notification_cycle_update_fail'
      opts = {
        agent: agent_link,
        channel: I18n.t("ticket_activities.ocs.notification_channel.#{OCS_CHANNEL_TYPE_BY_ID[activity.dig(:content, :event_info, :notification_channel, :id)].to_s}"),
        level: activity.dig(:content, :properties, :shift, :level)
      }
      if agent_info.present? && (error_message.eql?('invalid_contact') || error_message.eql?('Contact information is empty.'))
        key = key + '_invalid_contact_info'
      elsif error_message.eql?('notification_limit_exceeded')
        key = key + '_trial_limit_exceeded'
      elsif error_message.eql?('unsupported_region_for_sms')
        key = key + '_unsupported_sms_region'
      end
      opts[:agent_info] = agent_info
      I18n.t(key, **opts)
    end

    def notification_cycle_invaliddata(activity)
      activity_associations = activity.dig(:content, :associations)
      I18n.t('ticket_activities.ocs.notification_cycle_update_invalid_data',
             priority: generate_ticket_priority(activity_associations),
             schedule: gen_sch_without_shift_lnk(activity_associations))
    end

    def generate_schedule_link(activity_associations)
      generate_link({
          type: :schedule,
          id: activity_associations.dig(:schedule, :id),
          workspace_id: activity_associations.dig(:schedule, :product_workspace_id),
          name: activity_associations.dig(:schedule, :name),
          shift: activity_associations.dig(:shift, :name)
        })
    end

    def generate_escalation_policy_link(activity_associations)
      generate_link({
                      type: :escalation_policy,
                      workspace_id: activity_associations.dig(:schedule, :product_workspace_id),
                      schedule_id: activity_associations.dig(:schedule, :id),
                      id: activity_associations.dig(:escalation_policy, :id),
                      name: activity_associations.dig(:escalation_policy, :name),
                    })
    end

    def generate_shift_link(activity_associations)
      generate_link({
                      type: :shift,
                      workspace_id: activity_associations.dig(:schedule, :product_workspace_id),
                      schedule_id: activity_associations.dig(:schedule, :id),
                      id: activity_associations.dig(:shift, :id),
                      name: activity_associations.dig(:shift, :name),
                    })
    end

    def gen_sch_without_shift_lnk(associations)
      id = associations.dig(:schedule, :id)
      name = associations.dig(:schedule, :name)
      workspace_id = associations.dig(:schedule, :product_workspace_id)
      if workspace_id.present?
        "<a target='_blank' href='/ws/#{workspace_id}/a/admin/itom/oncall-schedules/#{id}'>#{name}</a>"
      else
        "<a target='_blank' href='/a/admin/itom/oncall-schedules/#{id}'>#{name}</a>"
      end
    end

    def generate_ticket_priority(associations)
      TicketConstants.translate_priority_name(associations.dig(:ticket, :priority))
    end

    def notification_open?(status)
      status.eql?(OCS_NOTIFICATION_STATUS_BY_NAME[:started]) ||
        status.eql?(OCS_NOTIFICATION_STATUS_BY_NAME[:escalate]) ||
        status.eql?(OCS_NOTIFICATION_STATUS_BY_NAME[:in_progress])
    end

    def notification_stopped?(status)
      status.eql?(OCS_NOTIFICATION_STATUS_BY_NAME[:resolve]) || status.eql?(OCS_NOTIFICATION_STATUS_BY_NAME[:stopped])
    end
  end
end
