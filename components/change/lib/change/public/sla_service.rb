# frozen_string_literal: true
module Change
  module Public
    class SlaService < Itil::Public::SlaService
      def entities_enumerator_for_escalation(overdue_till, escalation_type = :resolution_time)
        current_tenant.itil_changes.visible.where(is_escalated: false).where("#{escalation_types_hash[escalation_type][:attribute]} <= ? and updated_at >= ?", overdue_till.to_fs(:db), 2.months.ago).where.not(status: onhold_and_closed_statuses_from_cache).find_each(batch_size: 300)
      end

      def handle_sla_status_off(status_object)
        current_tenant.itil_changes.visible.preload(:change_state).where(status: status_object.status_id).where.not(due_by: nil).find_each do |change|
          set_sla_status_off(change.change_state)
        end
      end

      def handle_sla_status_on(status_object)
        # here current_tenant is always Account.current
        # also need to optimize the where condition here.
        current_tenant.itil_changes.visible.joins(:change_state).where(status: status_object.status_id).where.not(itil_change_states: { sla_timer_stopped_at: nil }).preload(:change_state).find_each do |change|
          next if change.due_by < change.change_state.sla_timer_stopped_at
          recompute_dueby(change)
        end
      end

      def entities_enumerator_for_violation_flags
        current_tenant.itil_changes.visible
          .select("itil_changes.id, itil_changes.account_id, itil_changes.due_by")
          .joins(:change_state)
          .where("(itil_changes.status NOT IN (?) OR itil_change_states.closed_at >= itil_changes.due_by)", onhold_and_closed_statuses_from_cache)
          .where("itil_change_states.sla_violated IS FALSE")
          .preload(:change_state)
          .where('itil_changes.updated_at >= ?', 2.months.ago)
          .find_each(batch_size: 300)
      end

      def update_changes_on_email_toggle
        conditions = "due_by <= '#{Time.zone.now.to_fs(:db)}' and status in (#{Account.current.change_status_id_by_sla_timer_from_cache[:on].join(',')}) and updated_at > '#{2.months.ago.to_fs(:db)}' AND deleted=false"
        SidekiqWorker.enqueue(Change::UpdateInBatches,
                              { current_tenant: { class: current_tenant.class.name, id: current_tenant.id }, updates_hash: { is_escalated: true, escalation_level: Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX }, conditions: conditions })
      end

      private

      def onhold_and_closed_statuses_from_cache
        Account.current.change_status_id_by_sla_timer_from_cache[:off]
      end

      def escalation_types_hash
        @escalation_types_hash ||= {
          resolution_time: {
            notification_type: EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION,
            attribute: :due_by
          }
        }
      end
    end
  end
end
