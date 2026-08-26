# frozen_string_literal: true
class MobileTodoController < ApiApplicationController
  include ReadsToSlave

  skip_before_action :load_object

  # GET /api/_/mobile/todo-count
  def todo_count
    render_view(MobileTodoBlueprint, Mobile::Todo.new(parsed_date, :day_todo), 200, count_options)
  end

  # GET /api/_/mobile/overdue-count
  def overdue_count
    render_view(MobileTodoBlueprint, Mobile::Todo.new(parsed_date, :overdue_todo), 200, count_options)
  end

  # GET /api/_/mobile/todo-list
  def todo_list
    render_view(MobileTodoBlueprint, Mobile::Todo.new(parsed_date, :day_todo), 200, listing_options)
  end

  # GET /api/_/mobile/overdue-list
  def overdue_list
    render_view(MobileTodoBlueprint, Mobile::Todo.new(parsed_date, :overdue_todo), 200, listing_options)
  end

  # GET /api/_/mobile/tickets-summary-count
  def tickets_summary_count
    agent_filter = params[:agent_filter] == 'true'
    summary_data = {}
    Mobile::Constants::TICKET_MOBILE_FILTERS.each do |filter_type|
      summary_data[filter_type] = filtered_tickets_count(filter_type, (filter_type != :new && agent_filter))
    end
    render_data(summary_data)
  end

  private

  def filtered_tickets_count(selector, agent_filter)
    filter_scope = current_account.tickets.exclude_archived_ws.permissible(current_user)
    filter_scope = filter_scope.assigned_to(current_user) if agent_filter
    filtered_tickets = ::Ticket::TicketsFilter.filter_records(filter(selector), current_user, filter_scope)
    filtered_tickets.unresolved.count
  end

  def parsed_date
    return Time.zone.now if params[:date].blank?
    date = Time.zone.parse(params[:date]) rescue Time.zone.now
    date || Time.zone.now
  end

  def count_options
    { view: :count_view, root: :results }
  end

  def listing_options
    { view: :list_view, associations: Mobile::Constants::TODO_ENTITIES_INCLUDES }
  end
end
