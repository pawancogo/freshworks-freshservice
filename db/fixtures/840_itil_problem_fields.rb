account = Account.current
FlexifieldDef.seed(:account_id, :module) do |s|
  s.account_id = account.id
  s.module = "Problem"
  s.name = "Problem_#{account.id}"
end

def self.problem_fields_data
  problem_field_data = [
    { name: "requester", label: "Requester", description: "Problem requester",
      required: true },

    { name: "subject", label: "Title", description: "Problem title",
      required: true },

    { name: "description", label: "Description", description: "Problem description",
      required: true } ,

    { name: "status", label: "Status", description: "Problem status",
      required: true },

    { name: "priority", label: "Priority", description: "Problem priority",
      required: true },

    { name: "impact", label: "impact", description: "Problem impact",
      required: true },

    { name: "group", label: "Problem Group", description: "Problem Group" },

    { name: "agent", label: "Assigned To", description: "Problem Owner" },

    { name: "department", label: "Department", description: "Select the department, the problem belongs to."},

    { name: "category", label: "Category", description: "Problem category"},

    { name: "planned_start_date", label: "Planned Start Date", description: "Planned Start Date", state: Helpdesk::TicketField::FIELD_STATES[:inactive] },

    { name: "planned_end_date", label: "Planned End Date", description: "Planned End Date", state: Helpdesk::TicketField::FIELD_STATES[:inactive]},

    { name: "planned_effort", label: "Planned Effort", description: "Planned Effort", state: Helpdesk::TicketField::FIELD_STATES[:inactive] }
  ]
  # after introducing sla policy for problem, due by is not a field and it becomes a property of a problem.

  problem_field_data.push({ name: "workspace_id", label: "Workspace", description: "Default Workspace",
                            field_type: 'default_workspace',
                            required: true,
                            choice: [],
                            position: 0,
                            required_for_closure: 1
                          })
  problem_field_data
end

def self.seed_problem_fields
  problem_fields = []
  problem_fields_data.each_with_index.map do |f, i|
    field = create_problem_field(f, i)
    problem_fields << field
  end
  Itil::ProblemField.import! problem_fields, validate: false, on_duplicate_key_update: [:name]
end

def self.create_problem_field(field, pos)
  return Itil::ProblemField.new(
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
  seed_problem_fields


  category_nested_fields = [{ name: "sub_category", label: "Sub-Category", description: "Problem Sub Category", level: 2},
                            { name: "item_category", label: "Item", description: "Problem Item", level: 3}]
  category_id = Itil::ProblemField.category_field.id

  Itil::NestedField.seed_many(:account_id, :name, :module_type,
                              category_nested_fields.each_with_index.map do |f|
                                {
                                  account_id: account.id,
                                  custom_form_field_id: category_id,
                                  name: f[:name],
                                  label: f[:label],
                                  description: f[:description],
                                  level: f[:level],
                                  module_type: "Itil::ProblemField",
                                  workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                                }
                              end
  )
end
