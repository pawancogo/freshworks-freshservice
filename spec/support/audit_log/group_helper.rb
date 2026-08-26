def get_groups_proxy(size=1)
  groups = size.times.map do
    create_group(@account,{:ticket_assign_type => 1, :name =>  Faker::Name.name})
  end
  Hash[
    groups.map do |group|
      [group.id.to_s, group]
    end
  ]
end

def mock_group_response(groups_proxy, action, options={})
  {
    "links": [],
    "data": groups_proxy.size.times.map {
      random_group_data(groups_proxy[groups_proxy.keys.sample], action, options[:update], options[:associated_object], options[:workspace_data])
    }
  }
end

private

def random_group_data(group, action, update, associated_object, workspace_data = nil)
  properties = {
      'id': group.id.to_s,
      'name': group.name,
      'ip_address': random_ip,
      'actor': {
          'name': 'System'
      }
  }
  if workspace_data
    properties[:'workspace'] = workspace_data
    properties[:'workspace_display_id'] = workspace_data[:workspace_id]
  end
  {
    'actor': {
      'type': '0',
      'id': '3'
    },
    'action': action,
    'timestamp': 3.days.ago.to_f,
    'content': {
      'type': 'group',
      'properties': properties,
      'changes': random_group_content(group, action, update, associated_object)
    }
  }
end


def random_group_content(group, action, update, associated_object)
  case action
  when 'create'
    {
      "name": [ nil, Faker::Name.name ],
      "business_function": [ nil, 'it' ]
    }
  when 'delete'
    {}
  when 'destroy'
    case update
    when 'disable_approval_requested'
      { 'approvals': {'approvable_id': [nil, 2], 'approval_status': [nil, 0], 'approver': {'id': 1, 'name': 'Support afdsa', 'email': 'sample@freshservice.com'}, 'actionable_method': 6, 'actionable_type': 'Group', 'requested_for': {'id': 12, 'name': 'Import Created Agent - 1', 'email': 'newcreated1@asdfasdflkjhb.com'}} }
    when 'disable_approval_approved'
      { 'approvals': {'approvable_id': [nil, 2], 'approval_status': [0, 1], 'approver': {'id': 1, 'name': 'Support afdsa', 'email': 'sample@freshservice.com'}, 'actionable_method': 6, 'actionable_type': 'Group', 'requested_for': {'id': 12, 'name': 'Import Created Agent - 1', 'email': 'newcreated1@asdfasdflkjhb.com'}} }
    when 'disable_approval_withdrawn'
      { 'approvals': {'approvable_id': [nil, 2], 'approval_status': [0, 3], 'approver': {'id': 1, 'name': 'Support afdsa', 'email': 'sample@freshservice.com'}, 'actionable_method': 6, 'actionable_type': 'Group', 'requested_for': {'id': 12, 'name': 'Import Created Agent - 1', 'email': 'newcreated1@asdfasdflkjhb.com'}} }

    else
      {}
    end
  when 'update'
    case update
    when 'name_change'
      {
        "name": [
          Faker::Name.name,
          group.name
        ]
      }
    when 'leader_agent_association'
      {
        "agents": {
          'add': [{
            "id": associated_object.id.to_s,
            "name": associated_object.name,
            "email": associated_object.email,
            "leader": true
          }]
        }
      }
    when 'leader_agent_disassociation'
      {
        "agents": {
          'remove': [{
            "id": associated_object.id.to_s,
            "name": associated_object.name,
            "email": associated_object.email,
            "leader": true
          }]
        }
      }
    when "agent_group_modification"
      {
        "agents": {
          'update': [{
                       "id": associated_object.id.to_s,
                       "name": associated_object.name,
                       "email": associated_object.email,
                       "leader": [false, true],
                       "observer": [false, true]
                     }]
        }
      }
    when "agent_group_modification_reverse"
      {
        "agents": {
          'update': [{
                       "id": associated_object.id.to_s,
                       "name": associated_object.name,
                       "email": associated_object.email,
                       "leader": [false, true],
                       "observer": [true, false]
                     }]
        }
      }
    when "grant_leader_permission"
      {
        "agents": {
            'update': [{
              "id": associated_object.id.to_s,
              "name": associated_object.name,
              "email": associated_object.email,
              "leader": [false, true]
            }]
          }
      }
    when "revoke_leader_permission"
      {
        "agents": {
            'update': [{
              "id": associated_object.id.to_s,
              "name": associated_object.name,
              "email": associated_object.email,
              "leader": [true, false]
            }]
          }
      }
    end
  end
end

def random_ip
  IPAddr.new(rand(2**32), Socket::AF_INET).to_s
end
