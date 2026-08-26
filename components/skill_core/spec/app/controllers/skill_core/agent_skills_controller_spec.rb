# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe SkillCore::AgentSkillsController, type: :controller, v2_controller: true do
  routes { SkillCore::Engine.routes }

  include ControllerHelper

  setup :activate_authlogic

  before do
    login_admin
    stub_private_api
    @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@agent.single_access_token, 'X')
  end

  let(:agent_id) { 1 }
  let(:skill_id) { 12345 }
  let(:mock_service) { double('service') }
  let(:success_response) { { data: 'success' } }
  let(:error_response) { { error: 'error message' } }

  describe '#index' do
    let(:index_params) do
      {
        page: 1,
        per_page: 5,
        filter: 'issue',
        search: 'oracle',
        agent_id: agent_id
      }
    end

    context 'when service call is successful' do
      before do
        allow(SkillCore::AgentSkills::Index).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(true)
        allow(mock_service).to receive(:success?).and_return(true)
        allow(mock_service).to receive(:response).and_return(success_response)
      end

      it 'returns successful response' do
        get :index, params: construct_params(index_params)[:params]
        expect(response.status).to eq(200)
      end
    end

    context 'when service call fails' do
      before do
        allow(SkillCore::AgentSkills::Index).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(false)
        allow(mock_service).to receive(:success?).and_return(false)
        allow(mock_service).to receive(:error).and_return(error_response)
        allow(mock_service).to receive(:status_code).and_return(400)
      end

      it 'returns error response' do
        get :index, params: construct_params(index_params)[:params]
        expect(response.status).to eq(400)
      end
    end
  end

  describe '#associate' do
    let(:associate_params) do
      {
        agent_skills: [
          {
            agent_id: 10,
            proficiency: 3,
            skill_id: 10
          },
          {
            agent_id: 10,
            proficiency: 3,
            skill_id: 11
          }
        ]
      }
    end

    context 'when service call is successful' do
      before do
        allow(SkillCore::AgentSkills::Associate).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(true)
        allow(mock_service).to receive(:success?).and_return(true)
        allow(mock_service).to receive(:response).and_return(success_response)
      end

      it 'returns successful response' do
        put :associate, params: construct_params(associate_params)[:params], as: :json
        expect(response.status).to eq(200)
      end
    end

    context 'when service call fails' do
      before do
        allow(SkillCore::AgentSkills::Associate).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(false)
        allow(mock_service).to receive(:success?).and_return(false)
        allow(mock_service).to receive(:error).and_return(error_response)
        allow(mock_service).to receive(:status_code).and_return(400)
      end

      it 'returns error response' do
        put :associate, params: construct_params(associate_params)[:params], as: :json
        expect(response.status).to eq(400)
      end
    end
  end

  describe '#dissociate' do
    let(:dissociate_params) do
      {
        agent_skills: [
          {
            agent_id: 10,
            skill_id: 10
          }
        ]
      }
    end

    context 'when service call is successful' do
      before do
        allow(SkillCore::AgentSkills::Dissociate).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(true)
        allow(mock_service).to receive(:success?).and_return(true)
        allow(mock_service).to receive(:response).and_return(success_response)
      end

      it 'returns successful response' do
        put :dissociate, params: construct_params(dissociate_params)[:params], as: :json
        expect(response.status).to eq(200)
      end
    end

    context 'when service call fails' do
      before do
        allow(SkillCore::AgentSkills::Dissociate).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(false)
        allow(mock_service).to receive(:success?).and_return(false)
        allow(mock_service).to receive(:error).and_return(error_response)
        allow(mock_service).to receive(:status_code).and_return(404)
      end

      it 'returns error response' do
        put :dissociate, params: construct_params(dissociate_params)[:params], as: :json
        expect(response.status).to eq(404)
      end
    end
  end

  describe '#disable' do
    let(:disable_params) do
      {
        agent_skills: [
          {
            agent_id: 10,
            skill_id: 10
          }
        ]
      }
    end

    context 'when service call is successful' do
      before do
        allow(SkillCore::AgentSkills::Disable).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(true)
        allow(mock_service).to receive(:success?).and_return(true)
        allow(mock_service).to receive(:response).and_return(success_response)
      end

      it 'returns successful response' do
        put :disable, params: construct_params(disable_params)[:params], as: :json
        expect(response.status).to eq(200)
      end
    end

    context 'when service call fails' do
      before do
        allow(SkillCore::AgentSkills::Disable).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(false)
        allow(mock_service).to receive(:success?).and_return(false)
        allow(mock_service).to receive(:error).and_return(error_response)
        allow(mock_service).to receive(:status_code).and_return(422)
      end

      it 'returns error response' do
        put :disable, params: construct_params(disable_params)[:params], as: :json
        expect(response.status).to eq(422)
      end
    end
  end

  describe '#enable' do
    let(:enable_params) do
      {
        agent_skills: [
          {
            agent_id: 10,
            skill_id: 10,
            enable: true,
            proficiency: 3,
            proficiency_updated_manually: false
          }
        ]
      }
    end

    context 'when service call is successful' do
      before do
        allow(SkillCore::AgentSkills::Enable).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(true)
        allow(mock_service).to receive(:success?).and_return(true)
        allow(mock_service).to receive(:response).and_return(success_response)
      end

      it 'returns successful response' do
        put :enable, params: construct_params(enable_params)[:params], as: :json
        expect(response.status).to eq(200)
      end
    end

    context 'when service call fails' do
      before do
        allow(SkillCore::AgentSkills::Enable).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(false)
        allow(mock_service).to receive(:success?).and_return(false)
        allow(mock_service).to receive(:error).and_return(error_response)
        allow(mock_service).to receive(:status_code).and_return(400)
      end

      it 'returns error response' do
        put :enable, params: construct_params(enable_params)[:params], as: :json
        expect(response.status).to eq(400)
      end
    end
  end

  describe '#update' do
    let(:update_params) do
      {
        agent_skill: {
          agent_id: 10,
          skill_id: 10,
          proficiency: 3
        }
      }
    end

    context 'when service call is successful' do
      before do
        allow(SkillCore::AgentSkills::Update).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(true)
        allow(mock_service).to receive(:success?).and_return(true)
        allow(mock_service).to receive(:response).and_return(success_response)
      end

      it 'returns successful response' do
        put :update, params: construct_params(update_params, false)[:params], as: :json
        expect(response.status).to eq(200)
      end
    end

    context 'when service call fails' do
      before do
        allow(SkillCore::AgentSkills::Update).to receive(:new).and_return(mock_service)
        allow(mock_service).to receive(:call).and_return(false)
        allow(mock_service).to receive(:success?).and_return(false)
        allow(mock_service).to receive(:error).and_return(error_response)
        allow(mock_service).to receive(:status_code).and_return(422)
      end

      it 'returns error response' do
        put :update, params: construct_params(update_params, false)[:params], as: :json
        expect(response.status).to eq(422)
      end
    end
  end

  describe 'parameter validation' do
    let(:validation_double) { double('validation') }

    before do
      allow(SkillCore::AgentSkills::AgentSkillValidation).to receive(:new).and_return(validation_double)
      allow(validation_double).to receive(:valid?).and_return(true)
      allow(validation_double).to receive(:errors).and_return([])
      allow(validation_double).to receive(:error_options).and_return({})
    end

    it 'validates parameters for index action' do
      get :index, params: construct_params({ agent_id: 1 })[:params]
      expect(SkillCore::AgentSkills::AgentSkillValidation).to have_received(:new)
    end

    it 'validates parameters for associate action' do
      put :associate, params: construct_params({ agent_skills: [] })[:params], as: :json
      expect(SkillCore::AgentSkills::AgentSkillValidation).to have_received(:new)
    end

    it 'validates parameters for dissociate action' do
      put :dissociate, params: construct_params({ agent_skills: [] })[:params], as: :json
      expect(SkillCore::AgentSkills::AgentSkillValidation).to have_received(:new)
    end

    it 'validates parameters for disable action' do
      put :disable, params: construct_params({ agent_skills: [] })[:params], as: :json
      expect(SkillCore::AgentSkills::AgentSkillValidation).to have_received(:new)
    end

    it 'validates parameters for enable action' do
      put :enable, params: construct_params({ agent_skills: [] })[:params], as: :json
      expect(SkillCore::AgentSkills::AgentSkillValidation).to have_received(:new)
    end

    it 'validates parameters for update action' do
      put :update, params: construct_params({ agent_skill: { agent_id: 1, skill_id: 1, proficiency: 3 } }, false)[:params], as: :json
      expect(SkillCore::AgentSkills::AgentSkillValidation).to have_received(:new)
    end

    it 'renders errors when index validation fails' do
      get :index, params: construct_params({ agent: nil })[:params]
      expect(response.status).to eq(400)
    end

    it 'calls render_errors when parameter validation fails' do
      allow(validation_double).to receive(:valid?).and_return(false)
      allow(validation_double).to receive(:errors).and_return(['Invalid parameter'])
      allow(validation_double).to receive(:error_options).and_return({ field: 'agent_id' })
      allow(controller).to receive(:render_errors)

      get :index, params: construct_params({ agent_id: 'invalid' })[:params]
      expect(controller).to have_received(:render_errors).with(['Invalid parameter'], { field: 'agent_id' })
    end
  end
end
