# frozen_string_literal: true

module Problem
  module WorkspaceHelper
    def wrap_cname(params)
      { problem: params }
    end

    def problem_params(options = {})
      {
        requester_id: options[:requester_id] || @agent.id,
        subject: options[:subject] || "New Problem #{(Time.zone.now.to_f * 1000).to_i}",
        status: options[:status] || 1,
        priority: options[:priority] || 1,
        impact: options[:impact] || 1,
        due_by: options[:due_by] || (Time.zone.now + 1.day).utc.iso8601,
        description: options[:description] || '<p>Testing</p>',
        workspace_id: options[:workspace_display_id] || primary_workspace.display_id,
      }
    end

    def ticket_problem_params(workspace, ticket)
      params = problem_params(workspace_display_id: workspace.display_id)
      params[:ticket_id] = ticket.display_id
      params[:type] = 'PROBLEM'
      params
    end

    def analysis_field_params(workspace)
      params = problem_params(workspace_display_id: workspace.display_id)
      params[:analysis_fields] = { problem_cause: { description: 'Problem cause description' },
                                   problem_symptom: { description: 'Problem symptom description' },
                                   problem_impact: { description: 'Problem impact description' } }
      params
    end

    def custom_field_params(workspace, custom_field_name, value)
      params = problem_params(workspace_display_id: workspace.display_id)
      params['custom_fields'] = { custom_field_name => value }
      params
    end

    def nested_field_params(workspace, custom_field_name, custom_field)
      params = custom_field_params(workspace, custom_field_name, custom_field.reload.choices.first[0])
      custom_field.nested_levels.each do |field|
        params['custom_fields'][nested_field_name(field[:name])] = nested_field_values(custom_field, field)
        params['custom_fields'][nested_field_name(field[:name])] = nested_field_values(custom_field, field)
      end
      params
    end
  end
end
