# frozen_string_literal: true

module Ocs
  module EscalationPolicyTicketMethods
    extend ActiveSupport::Concern

    included do
      before_update :handle_acknowledgement_change
      after_commit :trigger_ep, on: [:create, :update, :destroy], if: :trigger_ep?
      before_destroy :init_responders_to_destroy, prepend: true
    end

    # oncall_ticket alias is used only for mobile app. Use oncall_ticket? in other places
    def oncall_ticket?
      oncall_ticket_type? && oncall_ticket_criteria_met?
    end
    alias_method :oncall_ticket, :oncall_ticket?

    def ticket_with_responders?
      !!ticket_responders[0]
    end

    def oncall_ticket_criteria_met?
      ocs_enabled? && (group&.schedule? || ticket_with_responders?)
    end

    def oncall_responder?(user)
      oncall_ticket? && oncall_group_responder?(user)
    end

    def oncall_group_responder?(user)
      user && user.agent? && (ticket_responders_ids & user.agent_group_ids).any?
    end

    def oncall_ticket_type?
      incident? || major_incident?
    end

    def trigger_ep_on_responder_delete(params)
      return unless !responder_id? && oncall_ticket_type? && ocs_enabled? && active?

      params.deep_symbolize_keys!
      ep_params = {
        account_id: Account.current.id,
        incident_id: id,
        transaction_type: :update,
        changes: { group_id: [params[:deleted_group_id], nil] },
        del_gp_sch_id: params[:del_gp_sch_id],
        timestamp: DateTime.now.strftime('%Q').to_i
      }
      # Here, we could have called escalation_policy_service directly. But we don't want to open up
      # ep invocation to ticket methods. Hence taking the worker route.
      SidekiqWorker.enqueue(Ocs::IncidentNotificationsWorker, ep_params)
    end

    def acknowledged
      !!acknowledged_by_id
    end
    alias_method :acknowledged?, :acknowledged

    private

    def ocs_enabled?
      account.oncall_scheduling_enabled?
    end

    # create - start?
    # update/destroy - update?
    def trigger_ep?
      return false if Current::Ocs.ocs_triggered?
      if ocs_transaction_type == :create
        start_ocs?
      elsif ocs_transaction_type == :update
        update_ocs?
      else
        oncall_ticket? || init_responders_to_destroy[:group].size > 0 || init_responders_to_destroy[:user].size > 0
      end
    end

    def init_responders_to_destroy
      @responders_to_destroy ||= responders_to_destroy
    end

    def handle_acknowledgement_change
      return unless @model_changes.key?(Helpdesk::SchemaLessTicket.acknowledged_by_id)
      @model_changes[:acknowledged_by_id] = @model_changes.delete(Helpdesk::SchemaLessTicket.acknowledged_by_id)
    end

    def trigger_ep
      SidekiqWorker.enqueue(Ocs::IncidentNotificationsWorker, get_ep_params)
    end

    def start_ocs?
      (!responder_id? && !spam? && !deleted? && !import_id &&
        oncall_ticket? && active? && recently_created?)
    end

    # to not trigger OCS for tickets imported via APIs
    def recently_created?
      created_at > Time.zone.now - 5.minutes
    end

    # trigger OCS when ticket is being marked as spam/deleted
    # not otherwise (if they already are spam/deleted)
    def update_ocs?
      (
        (oncall_ticket? || previously_ocs_ticket?) &&
        (!spam? || @model_changes.key?(:spam)) &&
        (!deleted? || @model_changes.key?(:deleted))
      ) || (oncall_ticket_criteria_met? && ticket_type_changed_to_non_oncall?) # can make use of previously_ocs_ticket? here, handle oncall ticket via responder group here.
    end

    def ticket_type_changed_to_non_oncall?
      # For ESM enabled accounts, tickets type can be other than INCIDENT and SR as well
      @model_changes.key?(:ticket_type) && was_oncall_ticket_type? && !oncall_ticket_type?
    end

    def was_oncall_ticket_type?
      @model_changes[:ticket_type].first.eql?(TicketConstants::INCIDENT) || @model_changes[:ticket_type].first.eql?(TicketConstants::MAJOR_INCIDENT)
    end

    def previously_ocs_ticket?
      return false unless @model_changes.key?(:group_id) && ocs_enabled?
      valid_ticket_type = @model_changes.key?(:ticket_type) ? was_oncall_ticket_type? : oncall_ticket_type?
      valid_ticket_type && Group.find_by(id: @model_changes[:group_id].first)&.schedule?
    end

    def get_ep_params
      {
        account_id: account_id,
        incident_id: id,
        transaction_type: ocs_transaction_type,
        changes: slice_changes,
        responders_to_destroy: @responders_to_destroy,
        timestamp: DateTime.now.strftime('%Q').to_i
      }
    end

    def slice_changes
      return nil if ocs_transaction_type == :destroy

      # pls maintain the alphabetical order
      keys = [
        :acknowledged_by_id, :category, :deleted, :department_id_value, :flexifield_changes, :group_id, :impact, :item_category, :multi_select_changes,
        :non_filterable_tf_changes, :priority, :responder_id, :source, :spam, :status, :sub_category, :subject, :ticket_responders, :ticket_type, :urgency, :workspace_id
      ]

      @model_changes.slice(*keys)
    end

    def responders_to_destroy
      all_groups = {group: [], user: []}
      ticket_responders.includes(:group, :user).map do |responder|
        all_groups[:group] << { schedule_id: responder.group.ocs_schedule_id, responder_group: true } if responder.group&.schedule?
        all_groups[:user] << { user_id: responder.user.id, responder_group: false } if responder.user.present?
      end

      all_groups[:group].tap do |arr|
        arr.push({ schedule_id: group.ocs_schedule_id, responder_group: false }) if group&.schedule?
      end

      all_groups
    end

    def ocs_transaction_type
      if transaction_include_any_action?([:create])
        :create
      elsif transaction_include_any_action?([:update])
        :update
      elsif transaction_include_any_action?([:destroy])
        :destroy
      end
    end

    def ticket_responders_ids
      responder_ids = []
      ticket_responders.each do |responder|
        responder_ids << responder.object_id if responder.object_type.eql?('group')
      end
      responder_ids.compact
    end
  end
end
