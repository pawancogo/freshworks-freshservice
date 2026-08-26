# frozen_string_literal: true
module ExpectedPlaceholders
  JOURNEY_REQUESTER_NOTIFICATION_PLACEHOLDERS = {
    journey_request: [
      ['{{journey.id}}', 'Request ID', 'Request ID', 'journey_request_id'],
      ['{{journey.title}}', 'Title', 'Title', 'journey_request_title'],
      ['{{journey.group.name}}', 'Group Name', 'Group Name', 'journey_group_name'],
      ['{{journey.agent.name}}', 'Owner Name', 'Owner Name', 'journey_owner_name'],
      ['{{journey.agent.email}}', 'Owner Email', 'Owner Email', 'journey_owner_email'],
      ['{{journey.workspace}}', 'Workspace', 'Workspace', 'journey_workspace'],
      ['{{journey.creation_date}}', 'Creation date', 'Creation date', 'journey_creation_date'],
      ['{{journey.status}}', 'Status', 'Status', 'journey_status'],
      ['{{journey.support_portal_url}}', 'Request URL', 'Request URL', 'journey_url']
    ],
    requester: {
      '1' => {
        name: 'fg_basic_information',
        label: 'Basic Information',
        visibility: 1,
        placeholders: [
          ['{{journey.requester.name}}', 'Requester Name', '', 'journey_requester_name', { field_type: 'text' }],
          ['{{journey.requester.firstname}}', 'Requester first name', '', 'journey_requester_firstname', { field_type: 'text' }],
          ['{{journey.requester.lastname}}', 'Requester last name', '', 'journey_requester_lastname', { field_type: 'text' }],
          ['{{journey.requester.email}}', 'Requester Email', '', 'journey_requester_email', { field_type: 'text' }],
          ['{{journey.requester.phone}}', 'Requester phone number', '', 'journey_requester_phone', { field_type: 'text' }]
        ]
      },
      '2' => {
        name: 'fg_additional_information',
        label: 'Additional Information',
        visibility: 1,
        placeholders: [
          ['{{journey.requester.address}}', 'Requester address', '', 'journey_requester_address', { field_type: 'text' }],
          ['{{journey.requester.location_name}}', 'Requester Location', '', 'journey_requester_location_name', { field_type: 'text' }]
        ]
      }
    },
    requested_for: {
      '1' => {
        name: 'fg_basic_information',
        label: 'Basic Information',
        visibility: 1,
        placeholders: [
          ['{{journey.requested_for.name}}', 'Requested For Name', '', 'journey.requested_for_name', { field_type: 'text' }],
          ['{{journey.requested_for.firstname}}', 'Requested For first name', '', 'journey.requested_for_firstname', { field_type: 'text' }],
          ['{{journey.requested_for.lastname}}', 'Requested For last name', '', 'journey.requested_for_lastname', { field_type: 'text' }],
          ['{{journey.requested_for.email}}', 'Requested For Email', '', 'journey.requested_for_email', { field_type: 'text' }],
          ['{{journey.requested_for.phone}}', 'Requested For phone number', '', 'journey.requested_for_phone', { field_type: 'text' }]
        ]
      },
      '2' => {
        name: 'fg_additional_information',
        label: 'Additional Information',
        visibility: 1,
        placeholders: [
          ['{{journey.requested_for.address}}', 'Requested For address', '', 'journey.requested_for_address', { field_type: 'text' }],
          ['{{journey.requested_for.location_name}}', 'Requested For Location', '', 'journey.requested_for_location_name', { field_type: 'text' }]
        ]
      }
    },
    helpdesk: [
      ['{{service_desk_name}}', 'Service Desk name', 'Your main service desk portal name', 'helpdesk_name']
    ]
  }

  JOURNEY_OWNER_NOTIFICATION_PLACEHOLDERS = {
    journey_request: [
      ['{{journey.id}}', 'Request ID', 'Request ID', 'journey_request_id'],
      ['{{journey.title}}', 'Title', 'Title', 'journey_request_title'],
      ['{{journey.group.name}}', 'Group Name', 'Group Name', 'journey_group_name'],
      ['{{journey.agent.name}}', 'Owner Name', 'Owner Name', 'journey_owner_name'],
      ['{{journey.agent.email}}', 'Owner Email', 'Owner Email', 'journey_owner_email'],
      ['{{journey.workspace}}', 'Workspace', 'Workspace', 'journey_workspace'],
      ['{{journey.creation_date}}', 'Creation date', 'Creation date', 'journey_creation_date'],
      ['{{journey.status}}', 'Status', 'Status', 'journey_status'],
      ['{{journey.agent_portal_url}}', 'Request URL', 'Request URL', 'journey_url']
    ],
    requester: {
      '1' => {
        name: 'fg_basic_information',
        label: 'Basic Information',
        visibility: 1,
        placeholders: [
          ['{{journey.requester.name}}', 'Requester Name', '', 'journey_requester_name', { field_type: 'text' }],
          ['{{journey.requester.firstname}}', 'Requester first name', '', 'journey_requester_firstname', { field_type: 'text' }],
          ['{{journey.requester.lastname}}', 'Requester last name', '', 'journey_requester_lastname', { field_type: 'text' }],
          ['{{journey.requester.email}}', 'Requester Email', '', 'journey_requester_email', { field_type: 'text' }],
          ['{{journey.requester.phone}}', 'Requester phone number', '', 'journey_requester_phone', { field_type: 'text' }]
        ]
      },
      '2' => {
        name: 'fg_additional_information',
        label: 'Additional Information',
        visibility: 1,
        placeholders: [
          ['{{journey.requester.address}}', 'Requester address', '', 'journey_requester_address', { field_type: 'text' }],
          ['{{journey.requester.location_name}}', 'Requester Location', '', 'journey_requester_location_name', { field_type: 'text' }]
        ]
      }
    },
    requested_for: {
      '1' => {
        name: 'fg_basic_information',
        label: 'Basic Information',
        visibility: 1,
        placeholders: [
          ['{{journey.requested_for.name}}', 'Requested For Name', '', 'journey.requested_for_name', { field_type: 'text' }],
          ['{{journey.requested_for.firstname}}', 'Requested For first name', '', 'journey.requested_for_firstname', { field_type: 'text' }],
          ['{{journey.requested_for.lastname}}', 'Requested For last name', '', 'journey.requested_for_lastname', { field_type: 'text' }],
          ['{{journey.requested_for.email}}', 'Requested For Email', '', 'journey.requested_for_email', { field_type: 'text' }],
          ['{{journey.requested_for.phone}}', 'Requested For phone number', '', 'journey.requested_for_phone', { field_type: 'text' }]
        ]
      },
      '2' => {
        name: 'fg_additional_information',
        label: 'Additional Information',
        visibility: 1,
        placeholders: [
          ['{{journey.requested_for.address}}', 'Requested For address', '', 'journey.requested_for_address', { field_type: 'text' }],
          ['{{journey.requested_for.location_name}}', 'Requested For Location', '', 'journey.requested_for_location_name', { field_type: 'text' }]
        ]
      }
    },
    helpdesk: [
      ['{{service_desk_name}}', 'Service Desk name', 'Your main service desk portal name', 'helpdesk_name']
    ]
  }

  JOURNEY_TASK_STAKEHOLDER_NOTIFICATION_PLACEHOLDERS = {
    tasks: [
      ['{{task.id}}', 'Task ID', 'Unique Task ID', 'task_id'],
      ['{{task.name}}', 'Task Name', "Task's name", 'task_name'],
      ['{{task.title}}', 'Task Title', "Task's Title", 'task_title'],
      ['{{task.description}}', 'Task Description', "Task's description", 'task_description'],
      ['{{task.url}}', 'Task URL', "Task's URL", 'task_url'],
      ['{{task.journey.id}}', 'Parent Journey Request ID', "Parent Journey's ID", 'task_parent_journey_id'],
      ['{{task.journey.title}}', 'Parent Journey Request Subject', "Parent Journey's subject", 'task_parent_journey_subject']
    ],
    task_fields: [
      ['{{task.due_date}}', 'Task due date', "Task's due date", 'task_due_date'],
      ['{{task.status}}', 'Task Status', "Task's Status", 'task_status'],
      ['{{task.agent.name}}', 'Task Owner name', "Task's Owner name", 'task_owner_name'],
      ['{{task.agent.email}}', 'Task Owner Email', "Task's Owner Email", 'task_owner_email']
    ],
    parent_journey_requester: {
      '1' => {
        name: 'fg_basic_information',
        label: 'Basic Information',
        visibility: 1,
        placeholders: [
          ['{{task.journey.requester.name}}', 'Requester Name', '', 'task.journey_requester_name', { field_type: 'text' }],
          ['{{task.journey.requester.firstname}}', 'Requester first name', '', 'task.journey_requester_firstname', { field_type: 'text' }],
          ['{{task.journey.requester.lastname}}', 'Requester last name', '', 'task.journey_requester_lastname', { field_type: 'text' }],
          ['{{task.journey.requester.email}}', 'Requester Email', '', 'task.journey_requester_email', { field_type: 'text' }],
          ['{{task.journey.requester.phone}}', 'Requester phone number', '', 'task.journey_requester_phone', { field_type: 'text' }]
        ]
      },
      '2' => {
        name: 'fg_additional_information',
        label: 'Additional Information',
        visibility: 1,
        placeholders: [
          ['{{task.journey.requester.address}}', 'Requester address', '', 'task.journey_requester_address', { field_type: 'text' }],
          ['{{task.journey.requester.location_name}}', 'Requester Location', '', 'task.journey_requester_location_name', { field_type: 'text' }]
        ]
      }
    },
    parent_journey_requested_for: {
      '1' => {
        name: 'fg_basic_information',
        label: 'Basic Information',
        visibility: 1,
        placeholders: [
          ['{{task.journey.requested_for.name}}', 'Requested For Name', '', 'task.journey.requested_for_name', { field_type: 'text' }],
          ['{{task.journey.requested_for.firstname}}', 'Requested For first name', '', 'task.journey.requested_for_firstname', { field_type: 'text' }],
          ['{{task.journey.requested_for.lastname}}', 'Requested For last name', '', 'task.journey.requested_for_lastname', { field_type: 'text' }],
          ['{{task.journey.requested_for.email}}', 'Requested For Email', '', 'task.journey.requested_for_email', { field_type: 'text' }],
          ['{{task.journey.requested_for.phone}}', 'Requested For phone number', '', 'task.journey.requested_for_phone', { field_type: 'text' }]
        ]
      },
      '2' => {
        name: 'fg_additional_information',
        label: 'Additional Information',
        visibility: 1,
        placeholders: [
          ['{{task.journey.requested_for.address}}', 'Requested For address', '', 'task.journey.requested_for_address', { field_type: 'text' }],
          ['{{task.journey.requested_for.location_name}}', 'Requested For Location', '', 'task.journey.requested_for_location_name', { field_type: 'text' }]
        ]
      }
    },
    helpdesk: [
      ['{{service_desk_name}}', 'Service Desk name', 'Your main service desk portal name', 'helpdesk_name']
    ]
  }
end
