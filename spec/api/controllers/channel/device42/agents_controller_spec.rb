# frozen_string_literal: true

require 'spec_helper'
require_relative '../../shared_agents_controller_spec.rb'

module Channel
  module Device42
    RSpec.describe AgentsController, type: :controller, v2_controller: true do
      include ResponseFormatHelper
      include JsonPattern
      include ControllerTestHelper
      include WorkspaceTestHelper
      include UsersHelper
      include GroupHelper

      before_all do
        secret = Psych.load_file(
          Rails.root.join('config/service_configs.yml')
        )[Rails.env]['service_configs']['device_42']
        body = {
          "iss": 'device_42',
          "iat": (Time.now.utc.to_f * 1000).to_i,
          "exp": ((Time.now.utc + 7.days).to_f * 1000).to_i,
          "aud": 'Freshservice'
        }
        @token = JWT.encode(body, secret)
        @account.make_current
      end

      before(:each) do
        setup
        request.headers['Authorization'] = "Token #{@token}"
      end

      include_examples 'agents_index'

      describe '#fetch_agents' do
        let(:agent1) { add_test_agent(@account) }
        let(:agent2) { add_test_agent(@account) }
        let(:agent_ids) { [agent1.id, agent2.id] }

        it 'returns empty array when ids is blank' do
          get :fetch_agents, params: { ids: '' }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['agents']).to be_empty
        end

        it 'returns agents with valid ids' do
          get :fetch_agents, params: { ids: agent_ids.join(',') }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['agents'].size).to eq(2)
        end

        it 'includes skill_count when feature enabled and include_skill_count present' do
          allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
          allow_any_instance_of(AgentsController).to receive(:private_api?).and_return(true)
          service = double('SkillCore::AgentSkills::SkillCount')
          allow(::SkillCore::AgentSkills::SkillCount).to receive(:new).and_return(service)
          allow(service).to receive(:call).and_return(OpenStruct.new(success?: true, response: { agent1.id => 5 }))
          get :fetch_agents, params: { ids: agent1.id, include_skill_count: true }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['agents'].first['skill_count']).to eq(5)
        end

        it 'handles skill service failure' do
          allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
          allow_any_instance_of(AgentsController).to receive(:private_api?).and_return(true)
          service = double('SkillCore::AgentSkills::SkillCount')
          allow(::SkillCore::AgentSkills::SkillCount).to receive(:new).and_return(service)
          allow(service).to receive(:call).and_return(OpenStruct.new(success?: false, response: {}))
          get :fetch_agents, params: { ids: agent1.id, include_skill_count: true }, format: :json
          expect(response).to have_http_status(:ok)
        end

        it 'returns empty hash when agent_ids is blank in fetch_agent_with_skills' do
          allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
          allow_any_instance_of(AgentsController).to receive(:private_api?).and_return(true)
          # Pass non-existent IDs so @items will be empty, triggering the blank check
          get :fetch_agents, params: { ids: '999999', include_skill_count: true }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['agents']).to be_empty
        end

        it 'includes meta when route_iq enabled and private_api' do
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
          allow_any_instance_of(AgentsController).to receive(:private_api?).and_return(true)
          get :fetch_agents, params: { ids: agent1.id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['meta']['total_count']).to be_present
        end

        it 'uses api_v2 view when not private_api' do
          allow_any_instance_of(AgentsController).to receive(:private_api?).and_return(false)
          get :fetch_agents, params: { ids: agent1.id }, format: :json
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end
end
