# frozen_string_literal: true
class MobileTodoBlueprint < ApplicationBlueprint
  view :count_view do
    field :tickets do |todo_util, _options|
      todo_util.get_estickets_by_due_date(true)
    end
    field :tasks do |todo_util, _options|
      todo_util.get_tasks_by_due_date_count
    end
    field :changes do |todo_util, _options|
      todo_util.get_changes_by_end_date_count
    end
  end

  view :list_view do
    field :tickets do |todo_util, options|
      data = todo_util.get_estickets_by_due_date
      Ticket::TicketBlueprint.render_as_hash(data, view: :table_ui_private, include: options[:associations][:ticket])
    end
    field :tasks do |todo_util, options|
      data = todo_util.get_tasks_by_due_date
      Itil::ItTaskBlueprint.render_as_hash(data, view: :table_ui_private, include: options[:associations][:task])
    end
    field :changes do |todo_util, options|
      data = todo_util.get_changes_by_end_date
      Change::ChangeBlueprint.render_as_hash(data, view: :table_ui_private, include: options[:associations][:change])
    end
  end
end
