# frozen_string_literal: true

module RecipeTemplateConstants
  DEFAULT_TEMPLATE_FIELDS = {

    'convert_incident_to_bug_in_ado': [
      {
        'label': 'Azure DevOps Work Item ID',
        'field_type': 'custom_text',
        'module_name': 'ticket',
        'workspace_id': Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      }
    ],

    'link_jira_bug_with_incident': [
      {
        'label': 'Jira Issue ID',
        'field_type': 'custom_text',
        'module_name': 'ticket',
        'workspace_id': Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      }
    ],

    'update_incident_when_jira_issue_updated': [
      {
        'label': 'Jira Issue ID',
        'field_type': 'custom_text',
        'module_name': 'ticket',
        'workspace_id': Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      }
    ]

  }.freeze
end
