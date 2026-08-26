# frozen_string_literal: true
require 'spec_helper'

describe Itil::WorkflowOrchestrationCentralMethods do
  setup :activate_authlogic
  include Itil::WorkflowOrchestrationCentralMethods

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  SAMPLE_CACHED_RESPONSE = { installed_apps: { 'aws_ec2_-_orch' => { 'id' => '134', 'app_id' => '133', 'version_id' => '11341', 'display_name' => 'AWS EC2 - Orch', 'actions' => { 'createImage' => { 'name' => 'Create Image' } } } } }

  context 'Orchestration' do
    it 'build orchestration creation' do
      node_changes = [nil, {app_name: 'aws_ec2_-_orch', osr_config: {name: 'sample1'}, orch_configs: 'test', value: 'createImage'}]
      allow_any_instance_of(Itil::WorkflowOrchestrationCentralMethods).to receive(:load_orchestration_apps).and_return(SAMPLE_CACHED_RESPONSE)
      result = build_orchestration_changes(node_changes)
      change = { app_action: [nil, 'Create Image'], config_name: [nil, 'test'], app_name: [nil, 'AWS EC2 - Orch'], osr_config_name: [nil, 'sample1'] }
      expect(result).to eq(change)
    end

    it 'build orchestration creation - incase of osr not present' do
      node_changes = [nil, {app_name: 'aws_ec2_-_orch', orch_configs: 'test', value: 'createImage', orch_config_type: '2'}]
      allow_any_instance_of(Itil::WorkflowOrchestrationCentralMethods).to receive(:load_orchestration_apps).and_return(SAMPLE_CACHED_RESPONSE)
      result = build_orchestration_changes(node_changes)
      change = {app_action: [nil, 'Create Image'], app_name: [nil, 'AWS EC2 - Orch'], config_name: [nil, 'test']}
      expect(result).to eq(change)
    end

    it 'build orchestration creation - incase of app_name not present' do
      node_changes = [nil, {orch_configs: 'test', value: 'createImage', orch_config_type: '2'}]
      allow_any_instance_of(Itil::WorkflowOrchestrationCentralMethods).to receive(:load_orchestration_apps).and_return(SAMPLE_CACHED_RESPONSE)
      result = build_orchestration_changes(node_changes)
      change = {app_action: [nil, nil], config_name: [nil, 'test']}
      expect(result).to eq(change)
    end

    it 'build orchestration updation - old not eql new value' do
      node_changes = [{app_name: 'aws_ec2_-_orch', orch_configs: 'test', value: 'createImage', orch_config_type: 1}, {app_name: 'aws_ec2_-_orch', orch_configs: 'test', value: 'createImage', orch_config_type: 1}]
      allow_any_instance_of(Itil::WorkflowOrchestrationCentralMethods).to receive(:load_orchestration_apps).and_return(SAMPLE_CACHED_RESPONSE)
      result = build_orchestration_changes(node_changes)
      expect(result).to eq({})
    end
  end
end
