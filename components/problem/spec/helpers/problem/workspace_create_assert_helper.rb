# frozen_string_literal: true

module Problem
  module WorkspaceCreateAssertHelper
    def custom_field_assert(params, custom_field_name, custom_date = false)
      assert_response 201
      problem = parse_response(@response.body)['problem']
      assert_equal problem['workspace_id'], primary_workspace.display_id
      assert_equal problem['custom_fields'][custom_field_name], params['custom_fields'][custom_field_name] unless custom_date
      assert_equal problem['custom_fields'][custom_field_name].to_time.in_time_zone(current_user.time_zone).to_s, params['custom_fields'][custom_field_name].to_s if custom_date
    end

    def nested_field_assert(params, custom_field_name, custom_field)
      custom_field_assert(params, custom_field_name, false)
      problem = parse_response(@response.body)['problem']
      custom_field.nested_levels.each do |field|
        assert_equal problem['custom_fields'][nested_field_name(field[:name])], nested_field_values(custom_field, field)
        assert_equal problem['custom_fields'][nested_field_name(field[:name])], nested_field_values(custom_field, field)
      end
    end

    def analysis_fields_assert(params)
      assert_response 201
      problem = parse_response(@response.body)['problem']
      assert_equal problem['workspace_id'], primary_workspace.display_id
      analysis_field_assert_helper(params, problem)
    end

    def analysis_field_assert_helper(params, problem)
      assert_equal problem['analysis_fields']['problem_cause']['description_text'], params[:analysis_fields][:problem_cause][:description]
      assert_equal problem['analysis_fields']['problem_impact']['description_text'], params[:analysis_fields][:problem_impact][:description]
      assert_equal problem['analysis_fields']['problem_symptom']['description_text'], params[:analysis_fields][:problem_symptom][:description]
    end

    def attachment_assert(attachment)
      assert_response 201
      result = parse_response(@response.body)
      problem = @account.problems.find_by(display_id: result['problem']['id'])
      assert_equal problem.workspace_id, primary_workspace.display_id
      assert_equal problem.id, attachment&.reload.attachable_id
      assert_equal attachment&.attachable_type, 'Itil::Problem'
    end

    def cloud_attachment_assert
      assert_response 201
      result = parse_response(@response.body)
      problem = @account.problems.find_by(display_id: result['problem']['id'])
      assert_equal problem.workspace_id, primary_workspace.display_id
      cloud_file_problem_ids = Helpdesk::CloudFile.where(droppable_id: problem.id, droppable_type: 'Itil::Problem').map(&:droppable_id)
      assert cloud_file_problem_ids.include?(problem.id)
    end

    def group_agent_assert(group = nil, user = nil)
      result = parse_response(@response.body)
      assert_equal result['problem']['workspace_id'], primary_workspace.display_id
      assert_equal result['problem']['group_id'], group.id if group
      assert_equal result['problem']['agent_id'], user.id if user
    end

    def assert_for_create_problem_and_associate_with_ticket(ticket, result, problem)
      assert_response 201
      assert_equal result['problem']['workspace_id'], primary_workspace.display_id
      assert_equal ticket.reload.problems_attribute_for_getter, problem.id
    end
  end
end
