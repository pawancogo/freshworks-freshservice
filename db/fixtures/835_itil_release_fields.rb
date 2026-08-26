account = Account.current
FlexifieldDef.seed(:account_id, :module) do |s|
  s.account_id = account.id
  s.module = "Release"
  s.name = "Release_#{account.id}"
end

def self.release_fields_data
  release_field_data = [
    { name: "subject", label: "Subject", description: "Release subject",
      required: true },

    { name: "description", label: "Description", description: "Release description",
      required: true } ,

    { name: "planned_start_date", label: "Planned Start Date", description: "Planned Start Date",
      required: true },

    { name: "planned_end_date", label: "Planned End Date", description: "Planned End Date",
      required: true },

    { name: "status", label: "Status", description: "Release status",
      required: true },

    { name: "priority", label: "Priority", description: "Release priority",
      required: true },

    { name: "release_type", label: "Type", description: "Release type",
      required: true },

    { name: "group", label: "Group", description: "Release Group" },

    { name: "agent", label: "Assigned To", description: "Assigned To" },

    { name: "department", label: "Department", description: "Select the department, the release belongs to."},

    { name: 'category', label: 'Category', description: 'Release category'},

    { name: 'planned_effort', label: 'Planned effort', description: 'Planned effort', state: Helpdesk::TicketField::FIELD_STATES[:inactive]}
  ]
  release_field_data.push({ name: "workspace_id", label: "Workspace", description: "Default Workspace",
                            field_type: 'default_workspace',
                            required: true,
                            choice: [],
                            position: 0,
                            required_for_closure: 1
                          })
  release_field_data
end

def self.seed_release_fields
  release_fields = []
  release_fields_data.each_with_index.map do |f, i|
    field = create_release_field(f, i)
    release_fields << field
  end
  Itil::ReleaseField.import! release_fields, validate: false, on_duplicate_key_update: [:name]
end

def self.create_release_field(field, pos)
  return Itil::ReleaseField.new(
    name: field[:name],
    label: field[:label],
    description: field[:description],
    field_type: ( field[:field_type] || "default_#{field[:name]}" ),
    position: (field[:position] || pos + 1),
    api_name: field[:label].parameterize(separator: '_'),
    active: (field[:state] || Helpdesk::TicketField::FIELD_STATES[:active]),
    required: field[:required] || false,
    required_for_closure: field[:required_for_closure] || false,
    choices: field[:choices] || [],
    workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
    created_by: User.current&.id,
    updated_by: User.current&.id
  )
end

unless account.cloned_account?
  seed_release_fields


  category_nested_fields = [{ name: "sub_category", label: "Sub-Category", description: "Release Sub Category", level: 2},
                            { name: "item_category", label: "Item", description: "Release Item", level: 3}]
  category_id = Itil::ReleaseField.category_field.id

  Itil::NestedField.seed_many(:account_id, :name, :module_type,
                              category_nested_fields.each_with_index.map do |f|
                                {
                                  account_id: account.id,
                                  custom_form_field_id: category_id,
                                  name: f[:name],
                                  label: f[:label],
                                  description: f[:description],
                                  level: f[:level],
                                  module_type: "Itil::ReleaseField",
                                  workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                                }
                              end
  )
end
