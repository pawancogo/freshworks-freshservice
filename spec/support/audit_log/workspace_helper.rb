  # frozen_string_literal: true
  def mock_workspace_response(action, data = nil, workspace_id = nil)
    data ||= action
    {
        'links': [],
        'data': workspace_data(action, data, workspace_id)
    }
  end

  private

  def workspace_data(action, data, workspace_id = nil)
    {
        'actor': {
            'type': '0',
            'id': '3'
        },
        'action': action,
        'timestamp': 3.days.ago.to_f,
        'content': {
            'type': 'workspace',
            'properties': {
                'id': workspace_id || 21,
                'ip_address': '127.0.0.1',
                'name': 'Legal Team',
                'description': 'Test',
                'primary': false,
                'restricted': false,
                'preferences': {},
                'created_at': '2022-06-08T19:36:26+05:30',
                'updated_at': '2022-06-08T19:36:26+05:30',
                'display_id': workspace_id || 1,
                'workspace_filter': workspace_id || 87,
                'state': get_state(action),
                'template_type': 5,
                'actor': {
                    'name': 'System'
                }
            },
            'changes': workspace_content(data, workspace_id)
        }
    }
  end

  def get_state(action)
    action.eql?(:destroy) ? 2 : 0
  end

  def workspace_content(data, workspace_id = nil)
    case data.to_sym
    when :create
      { 'name': [ nil, 'Legal Team' ], 'description': [ nil, 'Test' ], 'state': [ nil, 0 ], 'template_type': [ nil, 5 ], 'display_id': [ nil, workspace_id || 87 ] }
    when :update
      { 'state': [ 0, 1 ],  'name': [ 'Legal Team', 'Test Update 2' ], 'description': [ 'Test', 'Update desc' ], 'primary': [ false, true ] }
    when :restricted_true
      { 'restricted': [false, true] }
    when :restricted_false
      { 'restricted': [true, false] }
    when :approval_approved
      {
        'approvals': {
          'approval_status': [
            0,
            1
          ],
          'approver': {
            'id': 15,
            'name': 'Muthu',
            'email': 'muthuselvam.kumaravel1@freshworks.com'
          },
          'actionable_method': 8,
          'actionable_type': 'Workspace',
          'requested_for': {
            'id': 15,
            'name': 'Muthu',
            'email': 'muthuselvam.kumaravel1@freshworks.com'
          }
        }
      }
    when :approval_requested
      {
        'approvals': {
          'approvable_id': [
            nil,
            73
          ],
          'approval_status': [
            nil,
            0
          ],
          'approver': {
            'id': 15,
            'name': 'Muthu',
            'email': 'muthuselvam.kumaravel1@freshworks.com'
          },
          'actionable_method': 8,
          'actionable_type': 'Workspace',
          'requested_for': {
            'id': 15,
            'name': 'Muthu',
            'email': 'muthuselvam.kumaravel1@freshworks.com'
          }
        }
      }
    when :approval_rejected
      {
        'approvals': {
          'approvable_id': [
            nil,
            73
          ],
          'approval_status': [
            0,
            2
          ],
          'approver': {
            'id': 15,
            'name': 'Muthu',
            'email': 'muthuselvam.kumaravel1@freshworks.com'
          },
          'actionable_method': 8,
          'actionable_type': 'Workspace',
          'requested_for': {
            'id': 15,
            'name': 'Muthu',
            'email': 'muthuselvam.kumaravel1@freshworks.com'
          }
        }
      }
    when :approval_cancelled
      {
        'approvals': {
          'approvable_id': [
            nil,
            73
          ],
          'approval_status': [
            0,
            3
          ],
          'approver': {
            'id': 15,
            'name': 'Muthu',
            'email': 'muthuselvam.kumaravel1@freshworks.com'
          },
          'actionable_method': 8,
          'actionable_type': 'Workspace',
          'requested_for': {
            'id': 15,
            'name': 'Muthu',
            'email': 'muthuselvam.kumaravel1@freshworks.com'
          }
        }
      }
    when :workspace_logo
      { 'workspace_logo': true }
    when :destroy
      { 'state': [ 1, 2 ], 'name': [ 'Legal Team', 'Legal Team_2' ] }
    when :empty_description
      { 'description': [ 'Test', nil ] }
    when :something
      { invalid_data: 1 }
    end
  end
