account = Account.current
FlexifieldDef.seed(:account_id, :module) do |s|
  s.account_id = account.id
  s.module = "Change"
  s.name = "Change_#{account.id}"
end

def self.get_field_type(field)
  field[:field_type] || "default_#{field[:name]}"
end

def self.get_default_field_options(field_type)
  return get_default_workspace_field_options if field_type == 'default_workspace'.freeze
  Itil::EnrichRfcFormFields.get_field_options(field_type).deep_stringify_keys!
end

def self.get_default_workspace_field_options
  field_options ||= {}
  field_options['meta'] ||= {}
  field_options['meta'].merge!({ visible_in_portal: false, editable_in_portal: false, required_in_portal: false }.deep_stringify_keys!)
  field_options
end

def self.change_fields_data
  change_field_data = [
    { name: "requester", label: "Requester", description: "Change requester",
      required: true},

    { name: "subject", label: "Subject", description: "Change subject",
      required: true },

    { name: "change_type", label: "Type", description: "Change Type",
      required: true },

    { name: "status", label: "Status", description: "Change status",
      required: true },

    { name: "priority", label: "Priority", description: "Change priority",
      required: true },

    { name: "impact", label: "Impact", description: "Change impact",
      required: true },

    { name: "risk", label: "Risk", description: "Change Risk",
      required: true },

    { name: "group", label: "Group", description: "Change Group" },

    { name: "agent", label: "Assigned To", description: "Assigned To" },

    { name: "description", label: "Description", description: "Change description",
      required: true },

    { name: "planned_start_date", label: "Planned Start Date", description: "Planned Start Date",
      required: true },

    { name: "planned_end_date", label: "Planned End Date", description: "Planned End Date",
      required: true },

    { name: "department", label: "Department", description: "Select the department, the change belongs to."},

    { name: "category", label: "Category", description: "Change category"},

    { name: 'change_window', label:'Maintenance Window', description: 'Default Maintenance window'},

    { name: 'planned_effort', label:'Planned effort', description: 'Planned effort', state: Helpdesk::TicketField::FIELD_STATES[:inactive], field_options: ''}
  ]
  change_field_data.push({ name: "workspace_id", label: "Workspace", description: "Default Workspace",
                           field_type: 'default_workspace',
                           required: true,
                           choice: [],
                           position: 0,
                           required_for_closure: 1
                         })
  change_field_data
end

def self.seed_change_fields
  change_fields = []
  change_fields_data.each_with_index.map do |f, i|
    field = create_change_field(f, i)
    change_fields << field
  end
  Itil::ChangeField.import! change_fields, validate: false, on_duplicate_key_update: [:name]
end

def self.create_change_field(field, pos)
  field_type = get_field_type(field)
  return Itil::ChangeField.new(
    name: field[:name],
    label: field[:label],
    description: field[:description],
    field_type: field_type,
    position: (field[:position] || pos + 1),
    api_name: field[:label].parameterize(separator: '_'),
    active: (field[:state] || Helpdesk::TicketField::FIELD_STATES[:active]),
    required: field[:required] || false,
    required_for_closure: field[:required_for_closure] || false,
    field_options: field[:field_options] || get_default_field_options(field_type),
    choices: field[:choices] || [],
    workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
    created_by: User.current&.id,
    updated_by: User.current&.id
  )
end

def self.change_planning_fields_data
  [
    {name: "change_reason", label: "Reason for Change", description: "Reason for Change", required: true},
    {name: "change_impact", label: "Impact", description: "Impact", required: true},
    {name: "change_plan", label: "Rollout Plan", description: "Rollout Plan", required: true},
    {name: "backout_plan", label: "Backout Plan", description: "Backout Plan", required: true}
  ]
end

def self.seed_change_analysis_fields
  Itil::ChangeAnalysisField.seed_many(:account_id, :name, :type,
    change_planning_fields_data.map do |f|
      field_type = get_field_type(f)
      {
      account_id: Account.current.id,
      name: f[:name],
      label: f[:label],
      description: f[:description],
      field_type: field_type,
      type: 'Itil::ChangeAnalysisField',
      position: nil,
      api_name: f[:label].parameterize(separator: '_'),
      active: (f[:state] || Helpdesk::TicketField::FIELD_STATES[:active]),
      required: false,
      required_for_closure: false,
      field_options: f[:field_options] || get_default_field_options(field_type),
      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      }
    end
  )
end

unless account.cloned_account?
  seed_change_fields
  seed_change_analysis_fields

  category_nested_fields = [{ name: "sub_category", label: "Sub-Category", description: "Change Sub Category", level: 2},
                            { name: "item_category", label: "Item", description: "Change Item", level: 3}]
  category_id = Itil::ChangeField.category_field.id

  Itil::NestedField.seed_many(:account_id, :name, :module_type,
                              category_nested_fields.each_with_index.map do |f|
                                {
                                  account_id: account.id,
                                  custom_form_field_id: category_id,
                                  name: f[:name],
                                  label: f[:label],
                                  description: f[:description],
                                  level: f[:level],
                                  module_type: "Itil::ChangeField",
                                  workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                                }
                              end
  )

end