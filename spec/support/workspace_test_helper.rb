# frozen_string_literal: true
module WorkspaceTestHelper

  def create_workspace(options)
    state = options.fetch(:state, 1)
    name = options[:name] || Faker::Name.name
    primary = options.fetch(:primary, true)
    template_type = options[:template_type] || Workspace::TEMPLATE_TYPE[:hr]
    seed_template_data = options.fetch(:seed_template_data, false)
    
    # Build the workspace with seed_template_data option to control fixture seeding
    @account.workspaces.create({
      name: name,
      state: state,
      template_type: template_type,
      primary: primary,
      seed_template_data: seed_template_data
    })
  end

  def create_workspace_ticket_field
    return if Account.current.ticket_fields.find_by(field_type: 'default_workspace')
    field = Account.current.ticket_fields.new(
      name: 'workspace_id',
      label: 'Workspace',
      label_in_portal: 'Issue related to',
      description: 'Default Workspace',
      position: 0,
      required: true,
      required_for_closure: true,
      field_type: 'default_workspace',
      visible_in_portal:  false
    )
    field.save
  end
  def create_change_workspace_field
    return if Account.current.change_fields.find_by(field_type: 'default_workspace')
    field_params = { name: 'workspace_id', label: 'Workspace', description: 'Default Workspace',
      field_type: 'default_workspace',
      required: true,
      position: 0,
      required_for_closure: 1
    }
    Account.current.change_fields.new(field_params).save
  end
end
