# frozen_string_literal: true
require_relative '../../../../spec_helper'

describe Helpdesk::OlaPolicy do
  setup :activate_authlogic

  before_all do
    @ola_policy = FactoryBot.build(:ola_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
                                    datatype: {ticket_type: 'text'}, conditions: {'all':[{'name':'change_type', 'operator':'is', 'value':'1', 'evaluate_on':'change'}]},
                                    escalations: { 'resolution' => {'1' => {time: '3600', agents_id: ["#{@agent_id}"], ag_list: ["#{@agent_id}"]}}})
    @ola_policy.save(validate: false)
    @ola_policy.reload
  end

  it 'should parse model changes with change conditions for default fields' do
    condition_data = { 'ola_detail_changes':{'resolution_time_unit':[nil, 1], 'resolution_time':[nil, 900] }, 'policy_type':[false, true], 'name':[nil, 'change task'], 'parent_entity':[nil, 2], 'conditions':[{}, {'all':[{'name':'change_type', 'operator':'is', 'value':'1', 'evaluate_on':'change'}, {'name':'impact', 'operator':'is', 'value':'1', 'evaluate_on':'change'}, {'name':'risk', 'operator':'is', 'value':'2', 'evaluate_on':'change'},  ]}], 'position':[nil, 35] }
    parsed_response = @ola_policy.parse_model_changes(condition_data)
    expected_result = {'match_type': :all, 'change_type':[{'operator':[nil, 'is'], 'value':[nil, '1'], 'evaluate_on':'change'}], 'impact':[{'operator':[nil, 'is'], 'value':[nil, '1'], 'evaluate_on':'change'}], 'risk':[{'operator':[nil, 'is'], 'value':[nil, '2'], 'evaluate_on':'change'}]}
    parsed_response[:conditions].symbolize_keys.eql?(expected_result)
  end

  it 'parse model changes for agent, group and department conditions' do
    department = @account.departments.first
    condition_data = {'ola_detail_changes':{'resolution_time_unit':[nil, 1], 'resolution_time':[nil, 900], 'override_bhrs':[false, true]}, 'policy_type':[false, true], 'name':[nil, 'change task'], 'parent_entity':[nil, 2], 'conditions':[{}, {'all':[ {'name':'group_id', 'operator':'is', 'value': @group.id.to_s, 'evaluate_on':'change'}, {'name':'owner_id', 'operator':'is', 'value': @agent.id.to_s, 'evaluate_on':'change'}, {'name':'department_id', 'operator':'is', 'value': department.id.to_s, 'evaluate_on':'change'}]}], 'position':[nil, 35]}
    parsed_response = @ola_policy.parse_model_changes(condition_data)
    expected_parsed_result = {'match_type': :all, 'group_id':[{'operator':[nil, 'is'], 'value':[[nil], ["#{@group.name}"]], 'evaluate_on':'change'}], 'owner_id':[{'operator':[nil, 'is'], 'value':[[nil], ["#{@agent.name}"]], 'evaluate_on':'change'}], 'department_id':[{'operator':[nil, 'is'], 'value':[[nil], ["#{department.name}"]], 'evaluate_on':'change'}]}
    parsed_response[:conditions].symbolize_keys.eql?(expected_parsed_result)
  end

  it 'parse model changes with escalation rules present' do
    escalate_level = {level1: 1, level2: 2, level3: 3}
    escalation_data = {'ola_detail_changes':{'resolution_time_unit':[nil, 1], 'resolution_time':[nil, 900], 'override_bhrs':[false, true]}, 'policy_type':[false, true], 'name':[nil, 'change task'], 'parent_entity':[nil, 2], 'conditions':[{}, {'all':[{'name':'impact', 'operator':'is', 'value':'1', 'evaluate_on':'change'} ]}], 'escalations':[{}, {'resolution':{'1':{'level':1, 'agents_id':[0], 'ag_list':[], 'time':7200}, '2':{'level':2, 'agents_id':[-1], 'ag_list':[], 'time':2592000}, '3':{'level':3, 'agents_id':[0, -1], 'ag_list':[@group.id], 'time':2592000}}}], 'position':[nil, 35]}
    escalation_hierarcy_response = @ola_policy.parse_model_changes(escalation_data)
    expected_hierarch_response = { "resolution_time_#{escalate_level[:level1]}" => [nil, 7200], "resolution_agents_id_#{escalate_level[:level1]}" => [nil, [0]], "resolution_to_escalate_to_#{escalate_level[:level1]}" => [nil, ['Assigned agent']], "resolution_time_#{escalate_level[:level2]}" => [nil, 2592000], "resolution_agents_id_#{escalate_level[:level2]}" => [nil, [-1]], "resolution_to_escalate_to_#{escalate_level[:level2]}" => [nil, ['Reporting Manager']], "resolution_time_#{escalate_level[:level3]}" => [nil, 2592000], "resolution_agents_id_#{escalate_level[:level3]}" => [nil, [-1, 0]], "resolution_to_escalate_to_#{escalate_level[:level3]}" => [nil, ['Assigned agent', 'Reporting Manager', "#{@group.name}"]], "resolution_ag_list_#{escalate_level[:level3]}" => [nil, [1]]}
    escalation_hierarcy_response[:escalation_hierarchy].eql?(expected_hierarch_response)
  end
end
