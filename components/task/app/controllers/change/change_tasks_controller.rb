class Change::ChangeTasksController < Task::ApplicationController
  include Itil::ApiTasksConcern
  def self.wrap_params
    [:change_task, exclude: [], format: [:json]].freeze
  end

  def transactional_action_privileges
    privilege_check(:manage_change_tasks)
  end

  def reordering_privileges
    return privilege_check(:edit_change_tasks_dependency) if action.eql?(:update_dependency)
    reorder_params_present? ? privilege_check(:reorder_change_tasks) : privilege_check(:manage_change_tasks)
  end
  def parent_module
    'Itil::Change'.freeze
  end

  wrap_parameters(*wrap_params)
end
