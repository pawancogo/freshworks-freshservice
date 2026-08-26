class Release::ReleaseTasksController < Task::ApplicationController
    include Itil::ApiTasksConcern
  def self.wrap_params
    [:release_task, exclude: [], format: [:json]].freeze
  end

  def transactional_action_privileges
    privilege?(:manage_release_tasks, @parent, options: {workspace_id: validatable_workspace_id})
  end

  def reordering_privileges
    return privilege_check(:edit_release_tasks_dependency) if action.eql?(:update_dependency)
    privilege_check("#{(reorder_params_present? ? 'reorder' : 'manage')}_release_tasks".to_sym)
  end

  def parent_module
    'Itil::Release'.freeze
  end

  wrap_parameters(*wrap_params)
end
