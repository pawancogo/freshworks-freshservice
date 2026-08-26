# frozen_string_literal: true
module Problem
  module Public
    class SlaService < Itil::Public::SlaService
      def entities_enumerator_for_escalation(overdue_till, escalation_type = :resolution_time)
        current_tenant.problems.visible.where(is_escalated: false).where("#{escalation_types_hash[escalation_type][:attribute]} <= ? and updated_at >= ?", overdue_till.to_fs(:db), 2.months.ago).where.not(status: onhold_and_closed_statuses_from_cache).find_each(batch_size: 300)
      end

      def update_problems_on_email_toggle
        conditions = "due_by <= '#{Time.zone.now.to_fs(:db)}' and status in (#{Account.current.problem_status_id_by_sla_timer_from_cache[:on].join(',')}) and updated_at > '#{2.months.ago.to_fs(:db)}' AND deleted=false AND manual_dueby=false"
        SidekiqWorker.enqueue(Problem::UpdateInBatches,
                              { current_tenant: { class: current_tenant.class.name, id: current_tenant.id }, updates_hash: { is_escalated: true, escalation_level: Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX }, conditions: conditions })
      end

      def handle_sla_status_off(status_object)
        current_tenant.problems.visible.preload(:problem_state).where(status: status_object.status_id).find_each do |problem|
          set_sla_status_off(problem.problem_state)
        end
      end

      def handle_sla_status_on(status_object)
        # here current_tenant is always Account.current
        # also need to optimize the where condition here.
        current_tenant.problems.visible.joins(:problem_state).where(status: status_object.status_id, manual_dueby: false).where.not(itil_problem_states: { sla_timer_stopped_at: nil }).preload(:problem_state).find_each do |problem|
          next if problem.due_by < problem.problem_state.sla_timer_stopped_at
          recompute_dueby(problem)
        end
      end

      def entities_enumerator_for_violation_flags
        current_tenant.problems.visible
          .select("itil_problems.id, itil_problems.account_id, itil_problems.due_by")
          .joins(:problem_state)
          .where("(itil_problems.status NOT IN (?) OR itil_problem_states.closed_at >= itil_problems.due_by)", onhold_and_closed_statuses_from_cache)
          .where("itil_problem_states.sla_violated IS FALSE")
          .preload(:problem_state)
          .where('itil_problems.updated_at >= ?', 2.months.ago)
          .find_each(batch_size: 300)
      end

      private

      def onhold_and_closed_statuses_from_cache
        Account.current.problem_status_id_by_sla_timer_from_cache[:off]
      end

      def escalation_types_hash
        @_escalation_types_hash ||= {
          resolution_time: {
            notification_type: EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION,
            attribute: :due_by
          }
        }
      end
    end
  end
end
