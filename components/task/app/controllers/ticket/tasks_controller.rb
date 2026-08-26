# frozen_string_literal: true
class Ticket::TasksController < Task::ApplicationController
  include Itil::ApiTasksConcern
  def self.wrap_params
    [:task, exclude: [], format: [:json]].freeze
  end

  def load_archive_supported_actions
    [:index, :show]
  end

  def transactional_action_privileges
    privilege_check(:manage_ticket_tasks)
  end

  def reordering_privileges
    return privilege_check(:edit_ticket_tasks_dependency) if action.eql?(:update_dependency)
    reorder_params_present? ? privilege_check(:reorder_ticket_tasks) : privilege_check(:manage_ticket_tasks)
  end

  def parent_module
    'Helpdesk::Ticket'.freeze
  end

  wrap_parameters(*wrap_params)
end
