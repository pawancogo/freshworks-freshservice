# frozen_string_literal: true

module Change
  module WorkspaceHelper
    def wrap_cname(params)
      { change: params }
    end

    def change_params(options = {})
      {
        requester_id: options[:requester_id] || @agent.id,
        subject: options[:subject] || "New Change #{(Time.zone.now.to_f * 1000).to_i}",
        status: options[:status] || 1,
        priority: options[:priority] || 1,
        impact: options[:impact] || 1,
        description: options[:description] || '<p>Testing</p>',
        change_type: options[:change_type] || 1,
        risk: options[:risk] || 1,
        workspace_id: options[:workspace_display_id] || primary_workspace.display_id,
      }.merge!(planned_params(options))
    end

    def planned_params(options = {})
      {
        planned_start_date: options[:planned_start_date] || (Time.zone.now + 1.day).utc.iso8601,
        planned_end_date: options[:planned_end_date] || (Time.zone.now + 5.days).utc.iso8601,
      }
    end

    def ticket_change_params(workspace, ticket)
      params = change_params(workspace_display_id: workspace.display_id)
      params[:ticket_id] = ticket.display_id
      params[:type] = 'CHANGE'
      params
    end

    def custom_field_params(workspace, custom_field_name, value)
      params = change_params(workspace_display_id: workspace.display_id)
      params['custom_fields'] = { custom_field_name => value }
      params
    end

    def custom_planning_field_params(workspace, custom_field_name, value)
      params = change_params(workspace_display_id: workspace.display_id)
      params['planning_fields'] = { custom_field_name => value }
      params
    end

    def nested_field_params(workspace, custom_field_name, custom_field)
      params = custom_field_params(workspace, custom_field_name, custom_field.reload.choices.first[0])
      custom_field.nested_levels.each do |field|
        params['custom_fields'][nested_field_name(field[:name])] = nested_field_values(custom_field, field)
      end
      params
    end

    def default_planning_field_params(workspace)
      params = change_params(workspace_display_id: workspace.display_id)
      params[:change_impact] = { description: 'test change impact' }
      params[:change_plan] = { description: 'test change plan' }
      params[:change_reason] = { description: 'test change reason' }
      params[:backout_plan] = { description: 'test backout plan' }
      params
    end
  end
end
