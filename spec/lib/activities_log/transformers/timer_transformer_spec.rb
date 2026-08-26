# frozen_string_literal: true
require 'spec_helper'

describe ActivitiesLog::Transformers::Modules::TimerNodeTransformer do
  setup :activate_authlogic
  include ActivitiesLog::Transformers::Modules::TimerNodeTransformer
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'timer' do
    it 'should transform timer create' do
      change_value = {'name': [nil, 'test'], 'time_value':[nil, 10], 'time_format': [nil, '2'], 'based_on_value': [nil, '2'], 'based_on_type': [nil, '2'], 'based_on_id': [nil, '2']}
      changes = timer_payload('create', change_value)
      result = workflow_timer_create(changes)
      compare = {content: "Added timer: <b>test</b>", sub_contents: ["The event \"Priority is changed from any to any\" links to this timer", "Added delay time as 10", "Added time format as Minutes", "Added based on as Business Hours", "Added based on type as Manually select business hours", "Added label \"test\""]}
      expect(result).to eq(compare)
    end

    it 'should transform timer update' do
      change_value = {'time_value':[10, 5], 'time_format': %w(2 2), 'based_on_value': %w(2 2), 'based_on_type': %w(2 2), 'based_on_id': %w(2 2)}
      changes = timer_payload('update', change_value)
      result = workflow_timer_update(changes)
      compare = {content: "Changed timer <b>test</b>", sub_contents: ["Modified delay time from 10 to 5"]}
      expect(result).to eq(compare)
    end

    it 'should transform timer delete' do
      change_value = {}
      changes = timer_payload('delete', change_value)
      result = workflow_timer_destroy(changes)
      compare = {sub_contents: [], content: ["deleted timer \"test\" linked to event \"Priority is changed from any to any\""]}
      expect(result).to eq(compare)
    end
  end

  def timer_payload(action_type, change_value)
    {
      'actor': {
        'id': 364,
        'name': 'TESTAgent1',
        'type': 0
      },
      'timestamp': 1626158719502,
      'object': {
        'type': 'workflow',
        'module_type': 'ticket',
        'id': 382,
        'module_id': 1
      },
      'account_id': '1591866802',
      'content': {
        'system_changes': [],
        'changes': change_value,
        'properties': {
          'node_name': 'test',
          'name': 'test',
          'additional_config': {
            'type': 3
          },
          'wf_node': 55001,
          'prev_node': {
            'id': 1,
            'name': 'Priority is changed from any to any ',
            'node_type': 'event'
          },
          'next_node': {},
          'module_type': 'ticket',
          'workflow_id': 382,
          'wf_node_id': 576,
          'wf_event_id': 402,
          'module_id': 1
        },
        'actor_name': 'TESTAgent1',
        'type': 'workflow_timer'
      },
      'action': "workflow_timer_#{action_type}"
    }
  end
end
