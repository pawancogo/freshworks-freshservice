# frozen_string_literal: true
require 'spec_helper'

describe ActivitiesLog::Transformers::Modules::WebrequestNodeTransformer do
  setup :activate_authlogic
  include ActivitiesLog::Transformers::Modules::WebrequestNodeTransformer
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'webrequest' do
    # rubocop:disable Style/StringLiterals
    it 'should transform webrequest create' do
      change_value = {'name':[nil, 'test'], 'url':[nil, 'test123'], 'auth_type':[nil, 1], 'request_type':[nil, 1], 'osr_config':[nil, 'test_osr'], 'auth_key': true, 'headers': false, 'auth_value': true}
      changes = webrequest_payload('create', change_value)
      result = workflow_webrequest_create(changes)
      compare = {content: 'Added webrequest <b>test</b>', sub_contents: ["The event \"Priority is changed from any to any\" links to this webrequest", 'Added Endpoint as test123', 'Added Authentication Type as API key', 'Added Request Type as GET', 'Added Orchestration Server as test_osr', 'Added Authentication Key', 'Added Authentication Value', "Added label \"test\""]}
      expect(result).to eq(compare)
    end

    it 'should transform webrequest update' do
      change_value = {'url': %w(test123 test123), 'auth_type':[1, 3], 'request_type':[1, 1], 'osr_config':[nil, 'test_osr'], 'auth_key': false, 'headers': true, 'auth_value': false}
      changes = webrequest_payload('update', change_value)
      result = workflow_webrequest_update(changes)
      compare = {content: 'Changed webrequest <b>test</b>', sub_contents: ['Modified Authentication Type from API key to No auth', 'Added Orchestration Server as test_osr', 'Modified Headers']}
      expect(result).to eq(compare)
    end

    it 'should transform webrequest delete' do
      change_value = {}
      changes = webrequest_payload('delete', change_value)
      result = workflow_webrequest_destroy(changes)
      compare = {sub_contents: [], content: ["deleted webrequest \"test\" linked to event \"Priority is changed from any to any\""]}
      expect(result).to eq(compare)
    end
    # rubocop:enable Style/StringLiterals
  end

  # rubocop:disable Metrics/MethodLength
  def webrequest_payload(action_type, change_value)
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
        'type': 'workflow_webrequest'
      },
      'action': "workflow_webrequest_#{action_type}"
    }
  end
  # rubocop:enable Metrics/MethodLength
end
