# frozen_string_literal: true

class Workload::UsersController < Workload::ApplicationController
  include ::FreshreleaseConfig
  include ReadsToSlave
  include WorkloadHelper
  include Workload::Constants

  skip_before_action :before_load_object, :load_object, :after_load_object, only: [:assignment_metrics]
  before_action :check_group_and_project_privilege, only: [:assignment_metrics]

  def assignment_metrics
    set_default_values
    whitelisted_entity_types.each { |module_type| send("#{module_type}_count") }
    set_max_count
    @response_data = { total: @assignments, unplanned: @unplanned, overdue: @overdue, planned: @planned }
    render '/response'
  end

  private

  def set_default_values
    @assignments = @unplanned = @overdue = @planned = 0
  end

  def tickets_count
    return unless current_user.privilege?(:manage_tickets)
    tickets = current_account.tickets.joins(:schema_less_ticket).where(responder_id: @user.id).visible.unresolved.permissible(current_user).pluck(Arel.sql('count(*)'),
     Arel.sql("count(case when (#{Helpdesk::SchemaLessTicket.planned_column} = false) then 1 else NULL end) as unplanned"),
     Arel.sql("count(case when (#{Helpdesk::SchemaLessTicket.planned_column} = true) then 1 else NULL end) as planned"),
     Arel.sql("count(case when (#{Helpdesk::SchemaLessTicket.planned_end_date_column} < CURRENT_TIMESTAMP()) then 1 else NULL end) as overdue")).first
    add_assignments(tickets)
  end

  def problems_count
    return unless current_user.privilege?(:view_problems) && !max_records
    problems = current_account.problems.where(owner_id: @user.id).visible.unresolved.permissible(current_user).pluck(itil_assignments_count_query).first
    add_assignments(problems)
  end

  def releases_count
    return unless current_user.privilege?(:view_releases) && !max_records
    releases = current_account.releases.where(owner_id: @user.id).visible.unresolved.permissible(current_user).pluck(itil_assignments_count_query).first
    add_assignments(releases)
  end

  def changes_count
    return unless current_user.privilege?(:view_changes) && !max_records
    changes = current_account.itil_changes.by_agent(@user.id).visible.unresolved.permissible(current_user).pluck(itil_assignments_count_query).first
    add_assignments(changes)
  end

  def itil_tasks_count
    return unless !max_records
    tasks = current_account.itil_tasks.by_agent(@user.id).non_completed_tasks.excluded_tasks.permissible(current_user).pick(itil_assignments_count_query)
    add_assignments(tasks)
  end

  def project_tasks_count
    return unless current_account.fr_pm_enabled? && current_user.pm_access? && !max_records && !is_assumed_user?
    issues_response = make_api(:fr_assignment_metrics, freshrelease_domain, { placeholder: { userId: @user.id } }, {})
    return unless issues_response[:status] == 200
    @assignments += issues_response[:body]['assignments']
    @unplanned += issues_response[:body]['unplanned']
    @overdue += issues_response[:body]['overdue']
    @planned += issues_response[:body]['assignments'] - issues_response[:body]['unplanned']
  end

  def max_records
    (@assignments > 100 && @unplanned > 100 && @overdue > 100 && @planned > 100)
  end

  def add_assignments(entity_metrics)
    @assignments += entity_metrics[0]
    @unplanned += entity_metrics[1]
    @planned += entity_metrics[2]
    @overdue += entity_metrics[3]
  end

  def set_max_count
    @planned = (@planned > 100) ? '100+' : @planned.to_s
    @assignments = (@assignments > 100) ? '100+' : @assignments.to_s
    @unplanned = (@unplanned > 100) ? '100+' : @unplanned.to_s
    @overdue = (@overdue > 100) ? '100+' : @overdue.to_s
  end

  def itil_assignments_count_query
    Arel.sql('count(*), count(case when (planned = false) then 1 else NULL end) as unplanned, count(case when (planned = true) then 1 else NULL end) as planned_item, count(case when (planned_end_date < CURRENT_TIMESTAMP()) then 1 else NULL end) as overdue')
  end

  def check_group_and_project_privilege
    @user = current_account.users.find(params[:id])
    return if current_user.id == @user.id
    permitted_member_ids = permitted_members([params[:id]])
    head :forbidden and return if permitted_member_ids.blank? || !@user.id.in?(permitted_member_ids)
  end

  def whitelisted_entity_types
    params[:entity_type]&.split(',').map { |entity_type| WLM_ASSIGNMENT_METRICS_ACTION_MAP[entity_type.pluralize.to_sym] }.compact || []
  end
end
