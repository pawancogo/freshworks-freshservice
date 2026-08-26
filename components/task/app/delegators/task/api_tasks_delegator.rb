# frozen_string_literal: true
module Task
  class ApiTasksDelegator < BaseDelegator
    # model level validations which were present earlier are moved to this file.
    # also, validations which should be performed in automators and skip the task creation/updation based on it should be placed in this file

    attr_accessor :workspace, :task_parent_mod, :task, :action
    validate :validate_title_value
    validate :validate_status_values, if: -> { status.present? && !action.eql?(:delete) }
    validate :validate_owner_id, if: -> { task.owner_id_changed? && owner_id.present? }
    validate :validate_group_id, if: -> { task.group_id_changed? && group_id.present? }
    validate :validate_agent_group, if: -> { (task.owner_id_changed? || task.group_id_changed?) && owner_id.present? && group_id.present? && errors[:group_id].empty? && errors[:owner_id].empty? }
    validate :validate_task_of_closed_ticket, if: -> { closed_parent? }
    validate :validate_planned_end_date_value, if: -> { (task.planned_start_date_changed? || task.planned_end_date_changed?) && planned_start_date.present? && planned_end_date.present? }
    validate :validate_planned_effort_value, if: -> { task.planned_effort_changed? && planned_effort.present? }
    validate :validate_maximum_task_count, if: -> { action.eql?(:create) }
    validate_for_account :workspace_access, mode: :msp, if: -> { Account.current.msp_client_acl? && owner_id.present? }

    def initialize(record, options = {})
      @task = record
      @task_parent_mod = options[:task_parent_mod]
      @action = options[:action]
      @total_parent_tasks = options[:total_tasks]
      @skip_validate_agent_group = record.group_id.nil? || record.owner_id.nil?
      @workspace = Account.current.workspaces_from_cache_by_display_ids[record.workspace_id]
      super(record)
    end

    private

    def workspace_access
      return if owner.nil? || WorkspaceStrategies::Helpers::User.fetch(:workspace_access, owner, workspace_id)
      errors.add(:owner_id, :no_workspace_access, workspace_id: workspace_id)
    end

    def validate_title_value
      errors.add(:title, message: ErrorConstants::ERROR_MESSAGES[:missing_field], code: :missing_field) if task.title.blank?
    end

    def validate_owner_id
      return validate_journey_task_owner_id if task.journey_task?

      agent = Account.current.all_agents_from_cache.detect { |agent| agent.user_id == owner_id.to_i }
      errors.add(:owner_id, I18n.t('itil.change.tasks.invalid_agent')) if agent.blank? || (status.present? && agent.present? && agent.deactivated_agent?)
    end

    def validate_group_id
      group = WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: @workspace).call.detect { |group| group.id == group_id.to_i }
      errors.add(:group_id, I18n.t('cmdb.contract.invalid_group_id')) if group.blank?
    end

    def validate_agent_group
      return if @skip_validate_agent_group
      is_agent_group_blank = WorkspaceStrategies::Scoper::Base.new(mod: :agent_groups, workspace: @workspace).call.where(user_id: owner_id.to_i, group_id: group_id.to_i, observer: false).blank?
      errors.add(:agent_id_and_group_id, I18n.t('itil.change.tasks.invalid_agent_group')) if is_agent_group_blank
    end

    def closed_parent?
      task.taskable.closed?
    end

    def validate_task_of_closed_ticket
      # If the ticket is reopened in automation, allow task creation, else if ticket is closed restrict the task addition
      if !(task.status_changed? and task.status.eql?(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]))
        errors.add(:task, I18n.t("itil.it_tasks.addition_or_updation_failed_on_closed_#{task.taskable_type.demodulize.downcase}"))
      else
        task.changes.each { |key, values| task[key] = values.first unless key.in?(%w(status closed_at)) }
      end
    end

    def validate_planned_end_date_value
      errors.add(:planned_end_date, I18n.t('itil.release.fields.proper_end_date')) if planned_end_date <= planned_start_date
    end

    def validate_planned_effort_value
      errors.add(:planned_effort, I18n.t('errors.maximum_effort_limit')) if planned_effort_in_minutes.to_i >= PlanningConcern::MAX_EFFORT
    end

    def validate_status_values
      taskable_mod = @task_parent_mod.split('_').first
      valid_statuses = (@task && Thread.current[:"va_action_#{@task.id}_#{Account.current.id}"]) ? Task::Status.fetch_status_ids(taskable_mod) : Task::Status.fetch_active_status_ids(taskable_mod)
      valid_status_present = valid_statuses.include?(status.to_i)
      return if valid_status_present
      errors.add(:status, message: :not_included, list: valid_statuses.join(','))
    end

    def validate_maximum_task_count
      errors.add(:task, I18n.t('itil.it_tasks.max_limit_reached', parent_type: task.taskable_type.demodulize.downcase)) if @total_parent_tasks >= 100
    end

    def validate_journey_task_owner_id
      user = Account.current.all_users_including_guest.find_by(id: owner_id.to_i)
      return unless user.blank? || (task.status.present? && user.deactivated_user?)

      errors.add(:owner_id, I18n.t('itil.change.tasks.invalid_owner'))
    end
  end
end
