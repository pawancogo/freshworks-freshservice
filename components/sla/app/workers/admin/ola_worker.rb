#frozen_string_literal: true
module Admin
  class OlaWorker < BaseWorker

    sidekiq_options queue: :ola, dead: false

    def perform(args)
      args.deep_symbolize_keys!
      RecurringJobsStatus.update_running(account_id: Account.current.id, job_type: :ola, job_id: args[:parent_jid]) rescue nil
      Rails.logger.info "Under OlaWorker Current account :: #{Account.current.inspect}"
      Rails.logger.info "Under OlaWorker Args :: #{args}"
      Account.current.workspaces.visible.each { |ws| process_ola_escalations(ws) }

      Account.current.workspaces.visible.each { |ws| update_task_ola_violation_flags(ws) } if Account.current.er_system_events_computation? || Account.current.er_system_events?
    end

    def process_ola_escalations(workspace)
      execute_on_db do
        # Since OLA notification is present at account level. When we make TASK_RESOLUTION_TIME_OLA_VIOLATION configurable, this will be fetched on workspace scope.
        ola_notification = Account.current.email_notifications.where(notification_type: EmailNotification::TASK_RESOLUTION_TIME_OLA_VIOLATION).first
        return unless ola_notification.agent_notification?
        @map_of_group_id_to_notifiable_agent_ids = {}
        map_of_parent_entity_key_to_default_ola = prepare_map_of_default_ola_policies workspace
        map_of_ola_id_to_rule_based_ola_object = prepare_map_of_rule_based_ola_policies workspace
        Current.agent_group_list = @map_of_group_id_to_notifiable_agent_ids
        handle_resolution_time_escalation(workspace, map_of_parent_entity_key_to_default_ola, map_of_ola_id_to_rule_based_ola_object)
      end
    end

    private

    def prepare_map_of_default_ola_policies(workspace)
      workspace.default_olas.index_by do |ola_policy|
        cache_agents_present_in_ola_policy_against_group(ola_policy, workspace)
        ola_policy.parent_entity
      end
    end

    def prepare_map_of_rule_based_ola_policies(workspace)
      workspace.ola_policies.rule_based.active.index_by do |ola_policy|
        cache_agents_present_in_ola_policy_against_group(ola_policy, workspace)
        ola_policy.id
      end
    end

    def cache_agents_present_in_ola_policy_against_group(ola_policy, workspace)
      return unless escalations_present?(ola_policy)
      ola_policy.escalations[:resolution].each do |_level, escalation_details|
        groups = escalation_details[:ag_list]
        next if groups.blank?
        uncached_group_list = groups - @map_of_group_id_to_notifiable_agent_ids.keys
        if uncached_group_list.present?
          agent_groups = workspace.agent_groups.includes(:group).
            where(groups: { type: 'Group' }, group_id: uncached_group_list).
            where("`groups`.`observer_notification` = true OR (`groups`.`observer_notification` = false AND `agent_groups`.`observer` = false)"). #either group observer notification is enabled or select just members from groups
            references(:group)
          agent_groups.each { |agent_group| ((@map_of_group_id_to_notifiable_agent_ids[agent_group.group_id] ||= []) << agent_group.user_id).uniq! }
        end
      end
    end

    def escalations_present?(ola_policy)
      ola_policy.escalations.present? && ola_policy.escalations[:resolution].present?
    end

    def handle_resolution_time_escalation(workspace, map_of_parent_entity_key_to_default_ola, map_of_ola_id_to_rule_based_ola_object)
      current_time_with_the_zone = Time.zone.now
      overdue_from = current_time_with_the_zone - OlaPolicy::Constants::SECONDS_IN_WEEK
      overdue_till = current_time_with_the_zone + OlaPolicy::Constants::SECONDS_IN_MONTH

      escalations_condition = { isescalated: false }
      escalations_condition.merge!({ ola_timer_stopped_at: nil })

      workspace.itil_tasks.includes(:task_state).
        where(itil_task_states: escalations_condition,
              updated_at: 2.months.ago..current_time_with_the_zone,
              due_date: overdue_from..overdue_till).
        where.not(itil_task_states: { ola_policy_id: false }).
        where.not(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]).
        find_each(batch_size: 300) do |task|
        Sharding.run_on_primary do
          ola_policy = map_of_ola_id_to_rule_based_ola_object[task.ola_policy_id] || map_of_parent_entity_key_to_default_ola[task.taskable_type_mod_key_for_ola]
          ola_policy.escalate_resolution_overdue task
        end
      end
    end

    TASKABLE_TYPE_TO_MOD = {
      'Helpdesk::Ticket' => 'ticket',
      'Itil::Problem' => 'problem',
      'Itil::Change' => 'change',
      'Itil::Release' => 'release'
    }.freeze

    def update_task_ola_violation_flags(workspace)
      Rails.logger.info("Updating OLA violation flags for account #{Account.current.id} and workspace #{workspace.id}")
      status_condition, bind_values = ola_violation_status_condition_and_binds

      tasks_scope_for_ola_violation(workspace, status_condition, bind_values).find_each(batch_size: 300) do |task|
        Sharding.run_on_primary do
          task.set_ola_violation_flag(manual_workflow_trigger: Account.current.er_system_events?, current_transaction: 'update', sneaky_save: true)
        end
      end
    end

    def ola_violation_status_condition_and_binds
      ola_timer_stopped_status_ids = TASKABLE_TYPE_TO_MOD.transform_values do |mod|
        Task::Status.fetch_ola_timer_stopped_status_ids(mod, Account.current).presence || [0]
      end
      condition = TASKABLE_TYPE_TO_MOD.keys.map do |taskable_type|
        "(itil_tasks.taskable_type = '#{taskable_type}' AND (itil_tasks.status NOT IN (?) OR itil_task_states.closed_at >= itil_tasks.due_date))"
      end.join(' OR ')
      binds = TASKABLE_TYPE_TO_MOD.keys.map { |taskable_type| ola_timer_stopped_status_ids[taskable_type] }
      [condition, binds]
    end

    def tasks_scope_for_ola_violation(workspace, status_condition, bind_values)
      workspace.itil_tasks
               .select('itil_tasks.id, itil_tasks.account_id, itil_tasks.due_date')
               .joins(:task_state)
               .where(status_condition, *bind_values)
               .where('itil_task_states.ola_violated IS FALSE')
               .preload(:task_state)
               .where(updated_at: 2.months.ago..Time.zone.now)
    end
  end
end
