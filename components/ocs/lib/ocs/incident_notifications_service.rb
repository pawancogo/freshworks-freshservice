# frozen_string_literal: true

module Ocs
  class IncidentNotificationsService
    attr_reader :ticket, :changes, :transaction_type, :del_gp_sch_id, :incident_id, :resp_schedule_id, :groups_to_destroy, :timestamp, :user_to_destroy

    def initialize(params)
      # Check if ticket is loading if the ticket is deleted. Also, ignore hard delete.
      @incident_id = params[:incident_id]
      @ticket = Helpdesk::Ticket.find_by(id: params[:incident_id])
      @changes = params[:changes] ? params[:changes].deep_symbolize_keys : nil
      @transaction_type = params[:transaction_type]
      @del_gp_sch_id = params[:del_gp_sch_id]
      @resp_schedule_id = params[:resp_schedule_id]
      @groups_to_destroy = params[:responders_to_destroy] ? params[:responders_to_destroy][:group].each(&:deep_symbolize_keys!) : params[:groups_to_destroy]
      @user_to_destroy = params[:responders_to_destroy] ? params[:responders_to_destroy][:user].each(&:deep_symbolize_keys!) : nil
      @timestamp = params[:timestamp]
    end

    def trigger_ep
      case transaction_type
      when 'create'
        trigger_ep_actions_on_create
      when 'update'
        trigger_ep_actions_on_update
      when 'destroy'
        trigger_ep_actions_on_destroy
      else
        Rails.logger.info("Invalid transaction type: #{transaction_type}")
        return
      end
    end

    private

    # multi_select_changes is relevant to custom fields.
    # pls maintain the alphabetical order
    EP_EVALUATION_KEYS = %i[category department_id_value flexifield_changes impact item_category multi_select_changes non_filterable_tf_changes priority source status subject sub_category ticket_type urgency].freeze

    def trigger_ep_actions_on_create
      return unless !ticket.responder_id? && ticket.oncall_ticket? && ticket.active?
      start_ep_notifications
    end

    def trigger_ep_actions_on_update
      # Although EP should be triggered on update of all ticket properties but certain action takes precedence
      # EP should be triggered in following cases:
      #   1. When a ticket is oncall ticket
      #     1. when ticket is marked invalid (spam/deleted/ticket_type])
      #     2. When resolved
      #     3. When responder assigned
      #     4. When acknowledged
      #     5. when responder groups are added
      #     6. When a group is changed (previously added group and the current group are OCS group)
      #   2. When group is deleted
      #   3. When group is changed in ticket, the previous group is OCS and current group is nil or non-ocs
      #   4. when workspace changed for incident
      #     1. when ticket moved to incident disbaled workspace, current notification should be cleared
      #     2. when ticket moved to non-ocs group in another workspace, destroy current notification
      #     3. when ticket moved to ocs group in another workspace, call ocs re-assign API
      #     4. when ticket moved to ocs group with responder in another workspace, call ocs re-assign API
      if ocs_group_deleted? # because of resp, ticket.oncall_ticket? condition is matching even in case of group unassign
        destroy_ep_notifications(del_gp_sch_id)
      elsif workspace_changed? && ticket.active?
        trigger_on_workspace_being_changed
      elsif ocs_group_unassigned? && (ticket.active? || resolved_now?)
        destroy_ep_notifications(removed_group&.ocs_schedule_id)
      elsif ticket.oncall_ticket?
        trigger_on_oncall_tkt_update
      elsif ticket_type_changed_to_non_oncall?
        clear_all_ep_notifications
      end
    end

    def trigger_on_workspace_being_changed
      query_params = {
        trigger_notification: false
      }
      previous_workspace_groups = previous_workspace_all_groups
      previous_workspace_users = previous_workspace_all_users
      if ticket_type_changed_to_non_oncall?
        destroy_all_ep_notifications
      elsif ocs_group_reassigned?
        responder_assigned? ? reassign_ep_notifications(previous_workspace_groups, previous_workspace_users, query_params) : reassign_ep_notifications(previous_workspace_groups, previous_workspace_users)
      elsif ocs_group_assigned?
        start_ep_notifications
      elsif ocs_group_unassigned? || previous_workspace_groups.present? || previous_workspace_users.present?
        destroy_all_ep_notifications
      end
      delete_previous_workspace_responders
    end

    def delete_previous_workspace_responders
      Helpdesk::TicketResponder.where(ticket_id: @ticket.id).each do |responders|
        Helpdesk::TicketResponder.where(id: responders).delete_all
      end
    end

    # Split this function based on the possible actions on active ticket and resolved / closed ticket.
    def trigger_on_oncall_tkt_update
      if clear_all?
        clear_all_ep_notifications
      elsif group_changed? && resolved_now?
        destroy_ep_notifications(removed_group&.ocs_schedule_id)
      elsif resolved_now?
        resolve_ep_notifications
      elsif trigger_ep_on_ticket_reopen?
        trigger_ep_on_ticket_reopen
      elsif acknowledged?
        acknowledge_ep_notifications
      elsif responder_assigned?
        trigger_ep_actions_on_responder_assigned
      elsif ticket_responders_changed? && ticket.active?
        start_ep_notifications
      elsif trigger_ep_on_group_change?
        trigger_ep_on_group_change
      elsif trigger_ep_on_responder_unassigned?
        trigger_ep_on_responder_unassigned
      elsif trigger_ep_on_priority_change?
        trigger_ep_on_priority_change
      elsif ep_relevant_properties_change?
        trigger_ep_on_other_property_changes
      end
    end

    def trigger_ep_actions_on_destroy
      if resp_group_destroy?
        destroy_ep_notifications(resp_schedule_id, true)
      else
        destroy_all_ep_notifications
      end
    end

    def trigger_ep_on_group_change
      if ocs_group_reassigned?
        reassign_ep_notifications([removed_group&.ocs_schedule_id])
      elsif ocs_group_assigned?
        start_ep_notifications
      end
    end

    def trigger_ep_on_priority_change
      reassign_ep_notifications([ticket.group.ocs_schedule_id])
    end

    def trigger_ep_on_ticket_reopen
      unacknowledge_ticket if ticket.acknowledged?
      reassign_ep_notifications([ticket.group.ocs_schedule_id])
    end

    def trigger_ep_on_responder_unassigned
      reassign_ep_notifications([ticket.group&.ocs_schedule_id].compact)
    end

    # revalaute ep on other property changes provided the ticket is oncall ticket and not assigned to any agent
    def ep_relevant_properties_change?
      (changes.keys & EP_EVALUATION_KEYS).any? && ticket.active? && ticket.oncall_ticket_criteria_met? && pending_responder_assignment?
    end

    def pending_responder_assignment?
      ticket.group&.schedule? && ticket.responder_id.blank?
    end

    def trigger_ep_on_other_property_changes
      reassign_ep_notifications([ticket.group&.ocs_schedule_id])
    end

    # Current::Ocs.ocs_triggered! is set here to stop OCS callbacks on ticket save
    def unacknowledge_ticket
      set_request_store
      ticket.unacknowledge
      ticket.save
    end

    def trigger_ep_actions_on_responder_assigned
      # When Ocs groups reassigned along with assigning responder
      # -> Reassign the group in ocs without triggering the notification for newer group
      # When Ocs groups asisgned along with assigning responder
      # -> Create the group in ocs without triggering the notification
      # Stop notifications if responder assigned on the existing ocs ticket.
      query_params = {
        trigger_notification: false
      }
      if ocs_group_replaced?
        reassign_ep_notifications([removed_group.ocs_schedule_id], [], query_params)
      elsif ocs_group_assigned?
        start_ep_notifications(query_params)
      elsif responder_added? && ticket.group&.schedule?
        stop_ep_notifications
      end
    end

    def stop_ep_notifications
      Oncall::Api::IncidentNotification.stop(stop_destroy_params)
    end

    def start_ep_notifications(query_params = nil)
      args = start_params
      args[:query_params] = query_params if query_params
      headers = {}.tap do |hsh|
        hsh['account-domain'] = Account.current.full_domain
      end
      Oncall::Api::IncidentNotification.start(args, headers: headers)
    end

    def clear_all_ep_notifications
      Oncall::Api::IncidentNotification.clear(clear_destroy_all_params)
    end

    def reassign_ep_notifications(old_schedule_id, old_user_ids = [], query_params = nil)
      args = start_params
      args[:old_schedule_id] = old_schedule_id
      args[:old_user_id] = old_user_ids
      args[:query_params] = query_params if query_params
      Oncall::Api::IncidentNotification.reassign(args)
    end

    def resolve_ep_notifications
      if ticket.group&.schedule?
        Oncall::Api::IncidentNotification.resolve(resolve_params)
      else
        Oncall::Api::IncidentNotification.clear(clear_destroy_all_params)
      end
    end

    def destroy_all_ep_notifications
      destroy_all = {
        account_id: Account.current.id,
        incident_id: incident_id,
        incident: {
          notification_group: workspace_changed? ? all_group_as_params : groups_to_destroy,
          individual_responders: workspace_changed? ? all_user_as_params : user_to_destroy
        },
        timestamp: timestamp
      }
      Oncall::Api::IncidentNotification.destroy(destroy_all)
    end

    def destroy_ep_notifications(old_schedule_id = nil, responder_group = false)
      args = stop_destroy_params(old_schedule_id, responder_group)
      Oncall::Api::IncidentNotification.destroy(args)
    end

    def acknowledge_ep_notifications
      return unless ticket.group&.schedule?
      ack_by_user = ticket.schema_less_ticket.acknowledged_by
      response = Oncall::Api::IncidentNotification.acknowledge(acknowledge_params(ack_by_user))
      set_ocs_in_sync(ack_by_user) if response.accepted?
    end

    # Setting ocs_in_syc here since the user who acknowledged the ticket will be saved in ocs users table
    def set_ocs_in_sync(user)
      return if user.ocs_in_sync?
      user.update_columns(text_uc01: user.text_uc01.deep_merge(user_preferences: { ocs_in_sync: true }))
    end

    def acknowledge_params(user)
      # User / Agent who acknowledged may not be part of any OCS group and he may not be synced to OCS.
      # In order to populate actor and associations for OCS activities, we need to sync user who acknowledged ticket.
      {
        account_id: Account.current.id,
        incident_id: ticket.id,
        incident: {
          notification_group: [{
            schedule_id: ticket.group.ocs_schedule_id,
            responder_group: false
          }]
        },
        user: UserBlueprint.render_as_hash(user, view: :ocs_internal),
        timestamp: timestamp
      }
    end

    def resolve_params
      {
        account_id: Account.current.id,
        incident_id: ticket.id,
        incident: {
          notification_group: [notification_group_payload(ticket.group.ocs_schedule_id, false)],
          workspace_id: ticket.workspace_id
        },
        timestamp: timestamp
      }
    end

    def start_params
      {
        account_id: Account.current.id,
        incident_id: ticket.id,
        incident: {
          subject: ticket.subject,
          priority: ticket.priority,
          human_display_id: ticket.human_display_id,
          display_id: ticket.display_id,
          notification_group: notification_group_params,
          individual_responders: individual_responder_params,
          urgency: ticket.urgency,
          impact: ticket.impact,
          tags: ticket.tags.map { |tag| tag.name },
          type: ticket.ticket_type,
          source: ticket.source,
          status: ticket.status,
          category: ticket.category,
          sub_category: ticket.sub_category,
          item_category: ticket.item_category,
          workspace_id: ticket.workspace_id,
          # department: ticket.department, # decide if we need to send the whole department object or just the name based on dto structure in OCS
          custom_field: ticket.custom_field_via_cache
        },
        timestamp: timestamp
      }
    end

    def stop_destroy_params(old_schedule_id = nil, responder_group = false)
      {
        account_id: Account.current.id,
        incident_id: ticket.id,
        incident: {
          notification_group: [{
            schedule_id: old_schedule_id.nil? ? ticket.group&.ocs_schedule_id : old_schedule_id,
            responder_group: responder_group
          }]
        },
        timestamp: timestamp
      }
    end

    def clear_destroy_all_params
      {
        account_id: Account.current.id,
        incident_id: ticket.id,
        incident: {
          notification_group: all_group_as_params,
          individual_responders: all_user_as_params,
          workspace_id: ticket.workspace_id
        },
        timestamp: timestamp
      }
    end

    def notification_group_params
      if ticket_responders_changed?
        Account.current.groups_from_cache.select do |group|
          ticket_responders_added(:group).include?(group.id)
        end.map do |group|
          notification_group_payload(group.ocs_schedule_id, true)
        end
      elsif ticket.group&.ocs_schedule_id?
        [notification_group_payload(ticket.group&.ocs_schedule_id, false)]
      else
        []
      end
    end

    def individual_responder_params
      responder_params = []
      ticket_responders_added(:user).each do |user_id|
        responder_params << user_id
      end
      responder_params
    end

    def notification_group_payload(schedule_id, is_responder)
      {
        schedule_id: schedule_id, responder_group: is_responder
      }
    end

    def all_group_as_params
      responders_group.tap do |arr|
        group_to_clear(arr)
      end.compact
    end

    def all_user_as_params
      ticket.ticket_responders.includes(:user).map do |responder|
        responder.user.id if responder.object_type == 'user' && responder.user
      end.compact
    end

    def group_to_clear(current_group)
      if (workspace_changed_ocs_group_unassigned? || workspace_changed_ticket_type_changed?) && removed_group
        current_group.push(notification_group_payload(removed_group.ocs_schedule_id, false))
      elsif ticket.group&.schedule?
        current_group.push(notification_group_payload(ticket.group.ocs_schedule_id, false))
      end
    end

    def responders_group
      ticket.ticket_responders.includes(:group).map do |responder_group|
        notification_group_payload(responder_group.group.ocs_schedule_id, true) if responder_group.object_type.eql?('group') && responder_group.group.ocs_schedule_id?
      end.compact
    end

    def previous_workspace_all_groups
      responders_group.map { |arr| arr[:schedule_id] }.tap do |arr|
        arr.prepend(removed_group.ocs_schedule_id) if removed_group&.ocs_schedule_id?
      end.compact
    end

    def previous_workspace_all_users
      ticket.ticket_responders.includes(:user).map do |responder|
        responder.user.id if responder.object_type.eql?('user')
      end.compact
    end

    def ticket_responders_added(type)
      return [] unless ticket_responders_changed? && changes[:ticket_responders][:added]
      changes[:ticket_responders][:added].map do |responder|
        responder[:id] if responder[:type] == type.to_s
      end.compact
    end

    def ticket_responders_changed?
      changes.key?(:ticket_responders)
    end

    def deleted_now?
      changes.key?(:deleted) && !changes[:deleted][0]
    end

    # when a ticket is being changed from a oncall supported ticket type to non-oncall ticket type
    def ticket_type_changed_to_non_oncall?
      changes.key?(:ticket_type) && !ticket.oncall_ticket_type?
    end

    def removed_group
      return unless changes[:group_id]
      @removed_group ||= Group.find_by(id: changes[:group_id][0])
    end

    def ocs_group_removed?
      return false unless changes.key?(:group_id)
      return false unless changes[:group_id][0].present? && changes[:group_id][0] != 0

      removed_group&.schedule? || false
    end

    def ocs_group_replaced?
      ocs_group_removed? && ocs_group_assigned?
    end

    def ocs_group_unassigned?
      ocs_group_removed? && !ticket.group&.schedule?
    end

    def ocs_group_assigned?
      changes.key?(:group_id) && !!ticket.group&.schedule?
    end

    def ocs_group_reassigned?
      !!removed_group&.schedule? && ocs_group_assigned?
    end

    def workspace_changed_ocs_group_unassigned?
      workspace_changed? && ocs_group_unassigned?
    end

    def workspace_changed_ticket_type_changed?
      workspace_changed? && ticket_type_changed_to_non_oncall?
    end

    def ocs_group_deleted?
      del_gp_sch_id.present?
    end

    def resolved_now?
      changes.key?(:status) && !ticket.active? &&
        ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.exclude?(changes[:status][0])
    end

    def reopened_now?
      changes.key?(:status) && ticket.active? &&
        ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(changes[:status][0])
    end

    def responder_assigned?
      attribute_changed?(:responder_id) && !attribute_removed?(:responder_id)
    end

    def responder_added?
      attribute_added?(:responder_id)
    end

    def acknowledged?
      ticket.acknowledged_by_id && attribute_changed?(:acknowledged_by_id)
    end

    def group_changed?
      attribute_changed?(:group_id)
    end

    def priority_changed?
      attribute_changed?(:priority)
    end

    def trigger_ep_on_group_change?
      group_changed? && ticket.active? && !ticket.responder_id?
    end

    def trigger_ep_on_priority_change?
      # To trigger reassign_ep_notifications on priority change,
      # ensure the priority changed, the ticket is active, there is no responder assigned,
      # and the assigned group is an OCS group (ticket.group.ocs_schedule_id? should return true).

      priority_changed? && ticket.active? && !ticket.responder_id? && ticket.group.ocs_schedule_id?
    end

    def trigger_ep_on_ticket_reopen?
      ticket.group&.schedule? && reopened_now? && !ticket.responder_id?
    end

    def trigger_ep_on_responder_unassigned?
      responder_unassigned? && ticket.active? && ticket.group&.schedule?
    end

    def responder_unassigned?
      attribute_removed?(:responder_id)
    end

    # extra check because worker will be triggered for on-call tickets in both scenarios -
    # mark as spam
    # unmark as spam
    def marked_as_spam?
      attribute_changed?(:spam) && changes[:spam].last
    end

    def clear_all?
      marked_as_spam? || deleted_now?
    end

    def resp_group_destroy?
      resp_schedule_id.present?
    end

    def attribute_added?(key)
      changes.key?(key) && changes[key][0].nil? && changes[key][1].present?
    end

    def attribute_removed?(key)
      changes.key?(key) && changes[key][0].present? && changes[key][1].nil?
    end

    def attribute_changed?(key)
      changes.key?(key) && changes[key][0] != changes[key][1]
    end

    def workspace_changed?
      changes.present? && attribute_changed?(:workspace_id)
    end

    def set_request_store
      Current::Ocs.ocs_triggered!
    end
  end
end
