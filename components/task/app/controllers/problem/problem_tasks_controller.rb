# frozen_string_literal: true
class Problem::ProblemTasksController < Task::ApplicationController
  include Itil::ApiTasksConcern
  def self.wrap_params
    [:problem_task, exclude: [], format: [:json]].freeze
  end

  def transactional_action_privileges
    privilege_check(:manage_problem_tasks)
  end

  def reordering_privileges
    return privilege_check(:edit_problem_tasks_dependency) if action.eql?(:update_dependency)
    reorder_params_present? ? privilege_check(:reorder_problem_tasks) : privilege_check(:manage_problem_tasks)
  end

  def parent_module
    'Itil::Problem'.freeze
  end

  wrap_parameters(*wrap_params)
end
