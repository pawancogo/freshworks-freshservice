# frozen_string_literal: true
require 'spec_helper'

describe ActivitiesLog::Transformers::Modules::ExpressionNodeTransformer do
  setup :activate_authlogic
  include ActivitiesLog::Transformers::Modules::ExpressionNodeTransformer
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer

  EXPRESSION_PAYLOAD = {actor: {id: 364, name: 'TESTAgent1', type: 0}, timestamp: 1626158719502, object: {type: 'workflow', module_type: 'ticket', id: 382, module_id: 1}, account_id: '1591866802', content: {system_changes: [], changes: {}, properties: {node_name: 'test', additional_config: {type: 3}, wf_node: 55001, prev_node: {id: 1, name: 'Priority is changed from any to any ', node_type: 'event'}, next_node: {}, module_type: 'ticket', workflow_id: 382, wf_node_id: 576, wf_event_id: 402, module_id: 1}, actor_name: 'TESTAgent1', type: 'workflow_expression'}}
  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'Expression' do
    it 'should transform expression create' do
      changes = EXPRESSION_PAYLOAD
      changes[:content][:changes] = {'name' => [nil, 'test'], 'exp_body' => [nil, '2+3'], 'output_type' => [nil, 'Date'] }
      changes[:action] = 'workflow_expression_create'
      result = workflow_expression_create(changes)
      expect(result[:content]).to eq('added expression <b>test</b>')
    end

    it 'should transform expression update' do
      changes = EXPRESSION_PAYLOAD
      changes[:content][:changes] = {'name' => %w(test test_changed), 'exp_body' => %w(2+3 3+4), 'output_type' => %w(Date Number) }
      changes[:action] = 'workflow_expression_update'
      result = workflow_expression_update(changes)
      expect(result[:content]).to eq('changed expression <b>test</b>')
    end

    it 'should transform expression delete' do
      changes = EXPRESSION_PAYLOAD
      changes[:action] = 'workflow_expression_delete'
      result = workflow_expression_destroy(changes)
      expect(result).not_to be_nil
    end
  end
end
