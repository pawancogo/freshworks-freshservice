# frozen_string_literal: true

module Task
  module ParentBusinessRules
    module Constants
      # Task BR action names
      TASK_BR_ACTIONS = %w[add_task edit_task delete_task].freeze

      # Map controller actions to task BR action names
      ACTION_TO_TASK_ACTION_NAME = {
        create: 'add_task',
        update: 'edit_task',
        destroy: 'delete_task',
        delete: 'delete_task'
      }.freeze
    end
  end
end
