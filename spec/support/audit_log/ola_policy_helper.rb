# frozen_string_literal: true
def mock_ola_policy_response(action, mod, options = [])
  {
    'links': [],
    'data': ola_policy_data(action, mod, options)
  }
end

private

def ola_policy_data(action, mod, options)
  {
    'actor': {
      'type': '0',
      'id': '3'
    },
    'action': action,
    'timestamp': 3.days.ago.to_f,
    'content': {
      'type': 'ola_policy',
      'properties': {
        'id': 21,
        'name': 'test ola policy',
        'ip_address': random_ip,
        'deleted': action.eql?(:destroy),
        'actor': {
          'name': 'System'
        }
      },
      'changes': ola_policy_content(action, mod, options)
    }
  }
end

def ola_policy_content(action, mod, options)
  case action.to_sym
  when :create
    {
      'conditions': ola_policy_conditions_hash(mod, options),
      'escalation_hierarchy': ola_policy_escalation_hash,
      'ola_detail_changes': ola_policy_detail_content,
      'name': [nil, 'test ola policy'],
      'description': [nil, 'applies for supply management tasks']
    }
  when :update
    {
      'conditions': ola_policy_conditions_hash(mod, options, true),
      'escalation_hierarchy': ola_policy_escalation_hash,
      'ola_detail_changes': ola_policy_detail_content,
      'name': ['test ola policy', 'update test ola policy'],
      'description': [['applies to tasks part of change management'], ['applies for supply management tasks']]
    }
  when :destroy
    {
     'name': ['test ola policy']
    }
  end
end

def ola_policy_conditions_hash(mod, options, update_operation = false)
  condition_hsh = {
    'match_type':'all'
  }
  options.each do |key|
    condition_hsh[key] = update_operation ? mock_condition_update_response(key, mod) : mock_condition_create_response(key, mod)
  end
  condition_hsh
end

def mock_condition_update_response(condition_key, mod)
  case condition_key
  when :group_id, :owner_id, :impact, :department_id, :risk, :change_type
    mock_response_for_default_fields(condition_key, mod)
  when :priority
    [{'operator': %w(is is), 'value': %w(1 3), 'evaluate_on':"#{mod}"}]
  when :title
    [{'operator': %w(is contains), 'value': %w(hello helloworld), 'evaluate_on':"#{mod}"}]
  when :urgency
    [{'operator': %w(is includes), 'value': ['1', %w(3 8)], 'evaluate_on':"#{mod}"}]
  when :release_type
    [{'operator': %w(includes is_empty), 'value': [%w(1 2), nil], 'evaluate_on':"#{mod}"}]
  when :ticket_type
    [{subcondition: { 'match_type': 'all' , 'requested_parent_catalog_item': [{'operator': %w(includes includes), 'value':[['Apple iMac'], ['Apple iMac', 'Adobe indesign']], 'evaluate_on': 'ticket'}], 'requested_parent_catalog_category': [{'operator': %w(does_not_include does_not_include), 'value': [['Hardware Provisioning'], ['Hardware Provisioning', 'Software Installation']], 'evaluate_on': 'ticket'}]}}]
  else
    [{'operator': ['includes', nil], 'value': [['Mac Book'], nil], 'evaluate_on':"#{mod}"}]
  end
end

def mock_response_for_default_fields(condition_key, mod)
  case condition_key
  when :group_id
    [{'operator': %w(is is), 'value':[['Capacity Management Team'], ['Incident Team']], 'evaluate_on': "#{mod}"}]
  when :owner_id
    [{'operator': %w(is is), 'value':[['Fstest'], ['test']], 'evaluate_on': "#{mod}"}]
  when :impact
    [{'operator': %w(is is), 'value': %w(2 1), 'evaluate_on': "#{mod}"}]
  when :department_id
    [{'operator': %w(is is), 'value':[['Sales'], ['Finance']], 'evaluate_on': "#{mod}"}]
  when :risk
    [{'operator': %w(is is), 'value': %w(1 2), 'evaluate_on': "#{mod}"}]
  when :change_type
    [{'operator': %w(is is), 'value': %w(1 2), 'evaluate_on': "#{mod}"}]
  end
end

def mock_condition_create_response(condition_key, mod)
  case condition_key
  when :group_id
    [{'operator':[nil, 'is'], 'value':[[nil], ['Incident Team']], 'evaluate_on': "#{mod}"}]
  when :owner_id
    [{'operator':[nil, 'is'], 'value':[[nil], ['test']], 'evaluate_on':"#{mod}"}]
  when :impact
    [{'operator':[nil, 'is'], 'value':[[nil], '1'], 'evaluate_on':"#{mod}"}]
  when :department_id
    [{'operator':[nil, 'is'], 'value':[[nil], ['Finance']], 'evaluate_on':"#{mod}"}]
  when :risk
    [{'operator':[nil, 'is'], 'value':[[nil], '2'], 'evaluate_on':"#{mod}"}]
  when :change_type
    [{'operator':[nil, 'is'], 'value':[[nil], '2'], 'evaluate_on':"#{mod}"}]
  when :priority
    [{'operator':[nil, 'is'], 'value':[[nil], '3'], 'evaluate_on':"#{mod}"}]
  when :title
    [{'operator': [nil, 'contains'], 'value': [nil, 'helloworld'], 'evaluate_on':"#{mod}"}]
  when :urgency
    [{'operator': [nil, 'is'], 'value': [nil, '3'], 'evaluate_on':"#{mod}"}]
  else
    [{'operator': %w(is contains), 'value': %w(Marvel DC), 'evaluate_on':"#{mod}"}]
  end
end

def ola_policy_escalation_hash
  level_hash = {level3: 3, level2: 2, level1: 1}
  {
    "resolution_time_#{level_hash[:level3]}":[nil, 2592000],
    "resolution_to_escalate_to_#{level_hash[:level3]}":[nil, ['Assigned agent', 'Reporting Manager', 'Capacity Management Team']],
    "resolution_agents_id_#{level_hash[:level3]}":[nil, [-1, 0]],
    "resolution_ag_list_#{level_hash[:level3]}":[nil, [74]],
    "resolution_agents_id_#{level_hash[:level2]}":[nil, [-1]],
    "resolution_to_escalate_to_#{level_hash[:level1]}":[nil, ['Assigned agent']],
    "resolution_time_#{level_hash[:level1]}":[nil, 7200],
    "resolution_agents_id_#{level_hash[:level1]}":[nil, [0]],
    "resolution_time_#{level_hash[:level2]}":[7200, 2592000],
    "resolution_to_escalate_to_#{level_hash[:level2]}":[nil, ['Reporting Manager']]
  }
end

def ola_policy_detail_content
  { 'resolution_time_unit':[nil, 1], 'resolution_time':[nil, 900], 'override_bhrs':[false, true]}
end

def random_ip
  IPAddr.new(rand(2**32), Socket::AF_INET).to_s
end
