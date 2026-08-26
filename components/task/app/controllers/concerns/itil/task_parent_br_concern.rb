# frozen_string_literal: true

module Itil
  module TaskParentBrConcern
    extend ActiveSupport::Concern

    def validate_task_action_business_rules
      return true unless task_business_rules_enabled?
      return true if @parent.blank?

      validator = build_parent_validator(@parent, action_name)
      return true unless validator

      validator.validate
    end

    def validate_bulk_tasks_parent_br_rules
      @br_failed_tasks = {}
      return unless task_business_rules_enabled?
      return if @items.blank?

      supported_items = @items.select { |task| task_br_supported?(task) }
      return if supported_items.blank?

      supported_items.group_by(&:taskable).each { |parent, tasks| validate_parent_tasks(parent, tasks) }
      remove_br_failed_tasks
    end

    private

    def validate_parent_tasks(parent, tasks)
      validator = build_parent_validator(parent, resolved_bulk_action_name)
      return unless validator

      result = validator.validate_and_collect_errors
      record_parent_br_failures(parent, tasks, result) unless result[:valid]
    end

    def record_parent_br_failures(parent, tasks, result)
      tasks.each do |task|
        @br_failed_tasks[task.display_id] = {}
      end
    end

    def build_parent_validator(parent, action)
      Task::ParentBusinessRules::ValidatorFactory.build(
        parent: parent,
        action_name: action,
        params: params,
        controller: self
      )
    end

    def resolved_bulk_action_name
      case action_name.to_sym
      when :update_multiple then :update
      when :delete_multiple then :destroy
      else action_name.to_sym
      end
    end
  end
end
