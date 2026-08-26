# frozen_string_literal: true

module Release
  module WorkspaceHelper
    def wrap_cname(params)
      { release: params }
    end

    def release_params(options = {})
      {
        subject: options[:subject] || "New Release #{(Time.zone.now.to_f * 1000).to_i}",
        status: options[:status] || 1,
        priority: options[:priority] || 1,
        description: options[:description] || '<p>Testing</p>',
        release_type: options[:release_type] || 1,
        planned_start_date: DateTime.now.utc.iso8601,
        planned_end_date: DateTime.now.days_since(1).utc.iso8601,
        workspace_id: options[:workspace_display_id] || primary_workspace.display_id,
      }
    end

    def planned_params(options = {})
      {
        planned_start_date: options[:planned_start_date] || (Time.zone.now + 1.day).utc.iso8601,
        planned_end_date: options[:planned_end_date] || (Time.zone.now + 5.days).utc.iso8601,
      }
    end

    def ticket_release_params(workspace, ticket)
      params = release_params(workspace_display_id: workspace.display_id)
      params[:ticket_id] = ticket.display_id
      params[:type] = 'RELEASE'
      params
    end

    def custom_field_params(workspace, custom_field_name, value)
      params = release_params(workspace_display_id: workspace.display_id)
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
