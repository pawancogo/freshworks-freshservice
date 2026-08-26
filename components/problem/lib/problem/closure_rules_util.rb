# frozen_string_literal: true
module Problem::ClosureRulesUtil
  def problem_closure_rules_array(model_obj)
    [:problem, :closed]
  end

  private

  def check_problem_time_tracker(problem)
    !problem.time_sheets.exists?
  end

  def check_incident_closed(problem)
    problem.list_incidents.active.not_closed.exists?
  end

  def check_incident_closed_or_resolved(problem)
    problem.list_incidents.active.unresolved.exists?
  end

  def check_problem_incompleted_tasks(problem)
    problem.itil_tasks.exclude_archived_ws.non_completed_tasks.exists?
  end

  def check_workaround_or_solution_added(problem)
    !problem.problem_articles.exists?
  end

  def check_analysis_completed(problem)
    !problem.problem_cause.present? || !problem.problem_impact.present? || !problem.problem_symptom.present?
  end
end
