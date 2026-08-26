import workspaces from 'freshservice/mirage/fixtures/workspaces/list';

export default {
  id: 1,
  created_at: '2023-05-05T17:45:23+05:30',
  updated_at: '2023-07-13T10:19:22+05:30',
  name: 'workspace_id',
  label: 'Workspace',
  description: 'Default Workspace',
  field_type: 'default_workspace',
  required: true,
  required_for_closure: true,
  position: 0,
  default_field: true,
  choices: workspaces.workspaces,
  nested_fields: [],
  workspace_id: null,
  placeholder: '',
  helptext: '',
  hint: false,
  content: null,
  displayed_to_agents: true,
  column_name: null,
  data_source: null,
  lookup_config: null,
  export_label: 'Workspace'
}