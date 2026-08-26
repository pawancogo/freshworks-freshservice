# frozen_string_literal: true
require 'spec_helper'

describe ActivitiesLog::Transformers::Modules::OrchestrationNodeTransformer do
  setup :activate_authlogic
  include ActivitiesLog::Transformers::Modules::OrchestrationNodeTransformer
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer

  SAMPLE_PAYLOAD = {actor: {id: 364, name: 'TESTAgent1', type: 0}, timestamp: 1626158719502, object: {type: 'workflow', module_type: 'ticket', id: 382, module_id: 1}, account_id: '1591866802', content: {system_changes: [], changes: {}, properties: {node_name: 'test', additional_config: {type: 2}, wf_node: 70001, prev_node: {id: 1, name: 'Priority is changed from any to any ', node_type: 'event'}, next_node: {}, module_type: 'ticket', workflow_id: 382, wf_node_id: 576, wf_event_id: 402, module_id: 1}, actor_name: 'TESTAgent1', type: 'workflow_orchestration'}}
  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'Orchestration' do
    it 'should transform orchestration/app node create' do
      changes = SAMPLE_PAYLOAD
      changes[:content][:changes] = {'name' => [nil, 'Create Image'], 'app_action' => [nil, 'createImage'], 'config_name' => [nil, 'AWS'], 'osr_config_name' => [nil, 'sample osr'], 'app_name' => [nil, 'AWS EC2 - Orch'] }
      changes[:action] = 'workflow_orchestration_create'
      result = workflow_orchestration_create(changes)
      expect(result[:content]).to eq('added app action <strong> test </strong>')
    end

    it 'should transform orchestration/app node update' do
      changes = SAMPLE_PAYLOAD
      changes[:content][:changes] = {'name' => %w(Create Image Create Images), 'osr_config_name' => %w(sample_osr sample) }
      changes[:action] = 'workflow_orchestration_update'
      result = workflow_orchestration_update(changes)
      expect(result[:content]).to eq('Modified app action <strong> test </strong>')
    end

    it 'should not transform orchestration/app node update if changes are empty' do
      changes = SAMPLE_PAYLOAD
      changes[:content][:changes] = {}
      changes[:action] = 'workflow_orchestration_update'
      result = workflow_orchestration_update(changes)
      expect(result[:content]).to(be_nil)
    end

    it 'should not transform orchestration/app node update if changes are same' do
      changes = SAMPLE_PAYLOAD
      changes[:content][:changes] = {'name' => %w(CreateImage CreateImage)}
      changes[:action] = 'workflow_orchestration_update'
      result = workflow_orchestration_update(changes)
      expect(result[:content]).not_to be_nil
    end

    it 'should transform orchestration/app node update - when node name is empty' do
      changes = SAMPLE_PAYLOAD
      changes[:content][:changes] = {'name' => %w(Create Image Create Images), 'osr_config_name' => %w(sample_osr sample) }
      changes[:content][:properties][:node_name] = nil
      changes[:action] = 'workflow_orchestration_update'
      result = workflow_orchestration_update(changes)
      expect(result[:content]).to eq('Modified app action <strong>  </strong>')
    end

    it 'should transform orchestration/app node delete' do
      changes = SAMPLE_PAYLOAD
      changes[:content][:changes] = {}
      changes[:action] = 'workflow_orchestration_delete'
      result = workflow_orchestration_destroy(changes)
      expect(result).not_to be_nil
    end
  end
end
