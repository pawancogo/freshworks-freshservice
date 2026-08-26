# frozen_string_literal: true
def mock_project_response(action, options)
  {
    'data': project_data(action, options)
  }
end

private

def project_data(action, options)
  properties = {
    'actor': {
      'name': 'Tyler Durden'
    }
  }
  properties.merge(project_properties(action, options))

  {
    'actor': {
      'type': '0',
      'id': '3'
    },
    'action': action,
    'timestamp': 3.days.ago.to_f,
    'content': {
      'type': 'project',
      'properties': properties,
      'changes': send("#{action}_project_changes".to_sym, options)
    }
  }
end

def project_properties(action, options)
  {
    'name': 'ITPM Audit Logs',
    'actual_start_date': nil,
    'priority': 'Medium',
    'start_date': nil,
    'story_points_progress': 0,
    'state': project_state(action, options),
    'parent_id': nil,
    'description': 'Thinking about building a new app? Use this template to easily get started.',
    'public_workspace': public_workspace(action, options),
    'owner_id': project_owner_id(action, options),
    'key': 'IAL1',
    'id': 41,
    'account_id': Account.current.id,
    'actual_end_date': nil,
    'progress': 0,
    'end_date': nil,
    'status': project_status(action, options),
    'template_flag': false,
    'created_at': '2024-12-09T14:41:42.000Z',
    'updated_at': '2024-12-09T14:41:42.000Z',
    'archived_at': nil,
    'ip_address': random_ip
  }
end

def create_project_changes(options)
  changes = changes_for_project_create
  case options[:source_of_creation]
  when 'jira'
    changes[:source_of_creation] = [nil, 'jira']
  when 'clone'
    changes[:source_of_creation] = [nil, 'clone']
    changes[:template_project_name] = [nil, 'ITPM Audit Log 5']
  end
  changes
end

def changes_for_project_create
  changes = {}
  changes.merge!(basic_properties_changes)
  changes.merge!(working_hours_changes)
  changes
end

def basic_properties_changes
  {
    name: [
        nil,
        'ITPM Audit Logs'
    ],
    state: %w[active initializing],
    priority_id: [
        nil,
        2
    ],
    description: [
        nil,
        'Thinking about building a new app? Use this template to easily get started.'
    ],
    owner_id: [
        nil,
        User.last.id
    ],
    status_id: [
        nil,
        'open'
    ],
    key: [
        nil,
        'IAL1'
    ]
  }
end

def working_hours_changes
  {
    working_hours: [
        nil,
        {
            '5': {
                'beginning_of_workday': '09:00',
                'end_of_workday': '17:00'
            },
            '1': {
                'beginning_of_workday': '09:00',
                'end_of_workday': '17:00'
            },
            '2': {
                'beginning_of_workday': '09:00',
                'end_of_workday': '17:00'
            },
            '3': {
                'beginning_of_workday': '09:00',
                'end_of_workday': '17:00'
            }
        }
    ],
    time_zone: [
        nil,
        'Chennai'
    ]
  }
end

def update_project_changes(options)
  return {} if options.blank?
  return jira_changes if options[:source_of_creation].present?
  return options[:multiple_changes] if options[:multiple_changes]
  changes = {}
  changes[options[:property_change].to_sym] = options[:changes]
  changes
end

def jira_changes
  {
    source_of_creation: [nil, 'jira'],
    name: [
        nil,
        'ITPM Audit Logs'
    ]
  }
end

def public_workspace(action, options)
  return true if action == :create || !(options[:property_change] == 'public_workspace')

  options[:changes][1]
end

def project_state(action, options)
  return 'initializing' if action == :create

  return 'active' if options[:changes].blank?

  return options[:changes][0]
end

def project_owner_id(action, options)
  return User.last.id if action == :create || !(options[:property_change] == 'owner_id')

  return options[:changes][1]
end

def project_status(action, options)
  return 'open' if action == :create || !(options[:property_change] == 'status_id')

  return options[:changes][1]
end

def random_ip
  IPAddr.new(rand(2**32), Socket::AF_INET).to_s
end
