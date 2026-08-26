# frozen_string_literal: true

module TimeTracking
  class TimeEntryDelegator < BaseDelegator
    include ::TimeTrackingConfigConstants
    include ::TimeTracking::AutoStartUtil

    attr_accessor :parent, :agent_id, :task_display_id, :time_spent, :action

    validate :valid_agent?
    validate :validate_task, if: -> { task_display_id && !errors.include?(:agent_id) }
    validate :validate_time_spent_format
    validate_for_account :validate_time_entry_creation, mode: :msp, if: -> { @action.eql?('create') }

    def initialize(options)
      params = options[:params]
      @parent = options[:parent]
      @action = options[:action]
      @agent_id = params[:agent_id] || User.current.id
      @task_display_id = params[:task_id]
      @time_spent = params[:time_spent]
    end

    private

    def valid_agent?
      return unless agent_id

      user = Account.current.agents_details_from_cache.find { |x| x.id == agent_id }
      errors.add(:agent_id, :invalid_agent, agent: agent_id) unless user
    end

    def validate_task
      task = parent.itil_tasks.find_by(display_id: task_display_id)
      unless task
        errors.add(:task_id, :invalid_task, id: task_display_id, module_type: parent.class.name.demodulize, parent: parent.display_id)
      else
        task_assignee = task.owner_id
        errors.add(:task_id, :invalid_task_assignee, id: task_display_id, agent_id: agent_id) if task_assignee.present? && agent_id != task_assignee
      end
    end

    def validate_time_spent_format
      return if time_spent.blank?
      return if valid_time_spent?(time_spent)
      errors.add(:time_spent, 'must be in HH:MM format')
    end

    def valid_time_spent?(time_str)
      !!(time_str =~ /^\d+:[0-5][0-9]$/)
    end

    def validate_time_entry_creation
      return if time_entry_creation_allowed?
      errors.add(:base, message: :time_entry_creation_disabled, code: :time_entry_creation_disabled)
    end

    def current_object
      parent
    end
  end
end
