# frozen_string_literal: true
class Itil::TaskUpdatesForOla < BaseWorker
  sidekiq_options queue: :task_update_for_ola

  def perform(args)
    current_account = Account.current
    taskable_id = args[:taskable_id]
    taskable_type = args[:taskable_type]
    return unless worker_allowed_to_run?(taskable_type, current_account)
    current_account.itil_tasks.includes(:task_state).
      where(taskable_id: taskable_id, taskable_type: taskable_type, itil_task_states: { isescalated: false, manual_ola: [nil, 0] }).
      where.not(itil_task_states: { ola_policy_id: nil }, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]).
      find_each(batch_size: 300) do |task|
      begin
        task.set_ola_policy(true)
        task.save!
      rescue => e
        NewRelic::Agent.notice_error(e)
      end
    end
  end

  private

  def worker_allowed_to_run?(taskable_type, current_account)
      current_account.ola_policies.rule_based.active.
        where(parent_entity: OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP[taskable_type.demodulize.downcase]).exists?
  end
end
