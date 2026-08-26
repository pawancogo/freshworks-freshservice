# frozen_string_literal: true
def mock_department_hypertail_response_create
  {
    data: {
      actor: { name: 'Test', id: '66', type: '0' }, timestamp: 1721651084295, object: { type: 'itil_department' }, account_id: '123', content: { associations: { head: {}, prime_user: {} }, system_changes: [], changes: { created_by: [nil, 66], name: [nil, 'Test department'], updated_by: [nil, 66], id: [nil, 104], account_id: [nil, 123], created_at: [nil, '2024-07-22T12:24:35Z'], api_name: [nil, 'test_department'], updated_at: [nil, '2024-07-22T12:24:35Z'] }, properties: { actor: { name: 'Test' }, name: 'Test department123', description: 'desc', domains: 'abc.com', head_name: 'head 1', prime_user_name: 'prime 1', id: 104, ip_address: '127.0.0.1', created_at: '2024-07-22T12:24:35Z', head_id: nil, updated_at: '2024-07-22T12:24:35Z', prime_user_id: nil }, type: 'itil_department' }, action: 'create'
    }
  }
end

def mock_department_hypertail_response_create_no_module_in_hash
  {
    data: {
      actor: { name: 'Test', id: '66', type: '0' }, timestamp: 1721651084295, object: { type: 'itil_department1' }, account_id: '123', content: { associations: { head: {}, prime_user: {} }, system_changes: [], changes: { created_by: [nil, 66], name: [nil, 'Test department'], updated_by: [nil, 66], id: [nil, 104], account_id: [nil, 123], created_at: [nil, '2024-07-22T12:24:35Z'], api_name: [nil, 'test_department'], updated_at: [nil, '2024-07-22T12:24:35Z'] }, properties: { actor: { name: 'Test' }, name: 'Test department123', id: 104, ip_address: '127.0.0.1', created_at: '2024-07-22T12:24:35Z', head_id: nil, updated_at: '2024-07-22T12:24:35Z', prime_user_id: nil }, type: 'itil_department1' }, action: 'create'
    }
  }
end

def mock_department_hypertail_response_update(dummy_requester)
  requester_info = dummy_requester.values.first
  {
    data: {
      actor: { name: 'Test', id: '66', type: '0' }, timestamp: 1721812393764, object: { type: 'itil_department' }, account_id: '123', content: { associations: { head: { name: 'Nikhil', email: 'nikhil.gabhane@freshworks.com', id: 66, helpdesk_agent: true, active: true }, prime_user: { name: 'Andrea', email: 'andrea@freshservice.com', id: 72, helpdesk_agent: false, active: false }, domains: 'abc.com' }, system_changes: [], changes: { head_id: [72, requester_info.id], prime_user_id: [nil, 72], domains: [nil, 'abc.com'], updated_at: ['2024-07-24T04:49:53-04:00', '2024-07-24T05:13:13-04:00'] }, properties: { actor: { name: 'Nikhil' }, created_by: 66, name: 'Test department', updated_by: 66, description: 'desc 1', prime_user_name: 'Andrea', domains: 'abc.com', id: 89, ip_address: '127.0.0.1', created_at: '2024-07-04T01:45:11-04:00', head_name: 'Nikhil', api_name: 'test_department', head_id: requester_info.id, updated_at: '2024-07-24T05:13:13-04:00', prime_user_id: 72 }, type: 'itil_department' }, action: 'update'
    }
  }
end

def mock_department_hypertail_response_update_without_head_prime
  {
    data: {
      actor: { name: 'Test', id: '66', type: '0' }, timestamp: 1721812393764, object: { type: 'itil_department' }, account_id: '123', content: { associations: { head: { name: 'Nikhil', email: 'nikhil.gabhane@freshworks.com', id: 66, helpdesk_agent: true, active: true }, prime_user: { name: 'Andrea', email: 'andrea@freshservice.com', id: 72, helpdesk_agent: false, active: false }, domains: 'abc.com' }, system_changes: [], changes: { description: ['desc 1', 'desc 2'], domains: ['abc.com', nil], updated_at: ['2024-07-24T04:49:53-04:00', '2024-07-24T05:13:13-04:00'] }, properties: { actor: { name: 'Nikhil' }, created_by: 66, name: 'Test department', updated_by: 66, description: 'desc 1', prime_user_name: 'Andrea', domains: 'abc.com', id: 89, ip_address: '127.0.0.1', created_at: '2024-07-04T01:45:11-04:00', head_name: 'Nikhil', api_name: 'test_department', head_id: 66, updated_at: '2024-07-24T05:13:13-04:00', prime_user_id: 72 }, type: 'itil_department' }, action: 'update'
    }
  }
end

def mock_department_hypertail_response_destroy
  {
    data: {
      actor: { name: 'Nikhil', id: '66', type: '0' }, timestamp: 1722324254388, object: { type: 'itil_department' }, account_id: '99887766563', content: { associations: {}, system_changes: [], changes: {}, properties: { actor: { name: 'Nikhil' }, created_by: 66, name: 'Test department 52', updated_by: 66, prime_user_name: 'Andrea', domains: '', id: 106, ip_address: '127.0.0.1', created_at: '2024-07-26T14:58:30-04:00', head_name: 'Nikhil', api_name: 'test_department_52', head_id: 66, updated_at: '2024-07-26T14:58:30-04:00', prime_user_id: 72 }, type: 'itil_department' }, action: 'destroy'
    }
  }
end
