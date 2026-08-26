# frozen_string_literal: true
require_relative '../../../../spec_helper'


describe Helpdesk::SlaPolicy do
  setup :activate_authlogic

  before_all do
    cond_data = {all: [{name: 'department_id', operator: 'includes', value: %w[5 2 7], evaluate_on: 'ticket'}, {name: 'ticket_type', operator: 'includes', value: ['Incident', 'Service Request'], field_type: 'custom_operator_list', subcondition_data: {all: [{name: 'requested_parent_catalog_item', parent_name: 'service_request', operator: 'includes', value: %w[33 34], evaluate_on: 'ticket'}]}, evaluate_on: 'ticket'}]}
    @sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
                                    datatype: {ticket_type: 'text'}, conditions: cond_data,
                                    escalations: {'response' => {'1' => {time: '1800', agents_id: ["#{@agent.id}"]}},
                                                  'resolution' => {'1' => {time: '3600', agents_id: ["#{@agent_id}"], ag_list: ["#{@agent_id}"]}}
                                                  })
    @sla_policy.save(validate: false)
    @sla_policy.reload
  end

  it 'should parse model changes update with v2' do
    source_condition = {all: [{name: 'ticket_type', operator: 'includes', value: ['Incident'], field_type: 'custom_operator_list', subcondition_data: {all: [{name: 'requested_parent_catalog_item', parent_name: 'service_request', operator: 'includes', value: %w[34], evaluate_on: 'ticket'}, {name: 'group_id', operator: 'includes', value: %w[1 2 3 4 5], evaluate_on: 'ticket'}]}, evaluate_on: 'ticket'}]}
    changes = {sla_detail_changes: {}, escalations: [ {response: {'1': {time: -605700, agents_id: [0, -1], ag_list: []}}}, @sla_policy.escalations], conditions: [ source_condition, @sla_policy.conditions] }
    result = @sla_policy.parse_model_changes(changes)
    expect(result).to eq(changes)
  end

  it 'should parse model changes without v2' do
    changes = {sla_detail_changes: {'4': {response_time: [nil, 900], resolution_time: [nil, 900], response_time_unit: [nil, 1], resolution_time_unit: [nil, 1]}, '3': {response_time: [nil, 900], resolution_time: [nil, 900], response_time_unit: [nil, 1], resolution_time_unit: [nil, 1]}, '2': {response_time: [nil, 900], resolution_time: [nil, 900], response_time_unit: [nil, 1], resolution_time_unit: [nil, 1]}, '1': {response_time: [nil, 900], resolution_time: [nil, 900], response_time_unit: [nil, 1], resolution_time_unit: [nil, 1]}}, escalations: [{}, {response: {'1': {time: -605700, agents_id: [0, 1], ag_list: []}}, resolution: {'1': {time: -605700, agents_id: [0, 1], ag_list: []}}}], conditions: [{}, {department_id: [5], group_id: [1], source: [2], ticket_type: ['Incident', 'Service Request'], requested_parent_catalog_category: [1], requested_parent_catalog_item: {ids: [1]}, category: {value: 'Hardware', nested_rules: [{name: 'sub_category', value: 'Computer'} , { name: 'item_category', value:'Mac' }]}}], name: [nil, 'no v2'], description: [nil, ''], position: [nil, 6]}
    allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:cond_v2_format?).and_return(false)
    result = @sla_policy.parse_model_changes(changes)
    expect(result).to eq(changes)
  end
end
