module ProblemTestHelper
  include GroupHelper
  include EmailConfigsHelper

  def problem_pattern(expected_output = {}, ignore_extra_keys = true, problem)
    description_html = format_html(problem, expected_output[:description]) if expected_output[:description]
    puts response.body
    if request[:action]=="update" || request[:action]=="create"
      problem.reload
    end
    {
        problem: {
            description_text: problem.description || nil,
            description: problem.description_html || nil,
            requester_id:  expected_output[:requester_id] || problem.requester_id || nil,
            id: problem.display_id || nil,
            group_id:  expected_output[:group_id] || problem.group_id || nil,
            priority:  expected_output[:priority] || problem.priority ||nil,
            status: expected_output[:status] || problem.status || nil,
            impact: expected_output[:impact] || problem.impact || nil,
            known_error: expected_output[:known_error] || problem.known_error || false,
            subject:  expected_output[:subject] || problem.subject || nil,
            department_id: expected_output[:department_id] || problem.department_id || nil,
            associated_change: expected_output[:associated_change] || problem.assoc_change_id || nil,
            agent_id: expected_output[:agent_id] || problem.owner_id || nil,
            due_by: expected_output[:due_by] || problem.due_by || nil,
            custom_fields: expected_output[:custom_fields] || {},
            analysis_fields: expected_output[:planning_fields] || {},
            created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
            updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
            category: expected_output[:category] || problem.category || nil,
            sub_category: expected_output[:sub_category] || problem.sub_category || nil,
            item_category: expected_output[:item_category] || problem.item_category || nil
        }
    }
  end
end

