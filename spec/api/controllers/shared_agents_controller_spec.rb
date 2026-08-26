# frozen_string_literal: true
require 'spec_helper'

RSpec.shared_examples 'agents_index' do
  context '2xx' do
    it 'agent query filter has department id - without search' do
      department_id = @account.departments.first.id
      add_test_agent(@account, department_users_attributes: ({ department_id: department_id }))
      get :index, params: controller_params(query: ("department_id:#{department_id}"))[:params]
      assert_response(200)
      response = parse_response(@response.body)
      expect((response['agents'].size == @account.agents.joins(:department_users).where('itil_department_users.department_id = ?', department_id).count)).to be_truthy
    end
  end

  context 'when agent_assignability feature is enabled' do
    it 'returns observer_of attribute for the agent' do
      allow_any_instance_of(WorkspacePrivilege).to receive(:report_role_change?).and_return(false)
      @test_esm_agent = add_test_agent(@account)
      @account.add_feature(:agent_assignability)
      test_group = create_group_with_agents(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: true, leader_list: [@test_esm_agent.id], agent_list: [@test_esm_agent.id], observer_list: [@test_esm_agent.id] })
      get :index, params: controller_params[:params]
      response = parse_response(@response.body)
      expect(response['agents'].select { |agent| agent['id'] == @test_esm_agent.id }.first['observer_of']).to eq([test_group.id])
    end
  end

  context 'when agent_assignability feature is disabled' do
    it 'skips setting observer_of attribute for the agent' do
      allow_any_instance_of(WorkspacePrivilege).to receive(:report_role_change?).and_return(false)
      @test_esm_agent = add_test_agent(@account)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      create_group_with_agents(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: true, leader_list: [@test_esm_agent.id], agent_list: [@test_esm_agent.id], observer_list: [@test_esm_agent.id] })
      get :index, params: controller_params[:params]
      response = parse_response(@response.body)
      expect(response['agents'].select { |agent| agent['id'] == @test_esm_agent.id }.first['observer_of']).to be_nil
    end
  end

  context 'when group type is not Group' do
    it 'does not return the respective group id in member_of list for the agent' do
      allow_any_instance_of(WorkspacePrivilege).to receive(:report_role_change?).and_return(false)
      @test_esm_agent = add_test_agent(@account)
      test_group = create_group_with_agents(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, restricted: true, leader_list: [@test_esm_agent.id], agent_list: [@test_esm_agent.id], observer_list: [@test_esm_agent.id] })
      test_group.update(type: 'Itil::Cab')
      get :index, params: controller_params[:params]
      response = parse_response(@response.body)
      expect(response['agents'].select { |agent| agent['id'] == @test_esm_agent.id }.first['member_of']).to be_empty
    end
  end
end
