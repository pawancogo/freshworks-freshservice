# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe IntelligentAssignment::PoliciesController, type: :controller, v2_controller: true do
  routes { IntelligentAssignment::Engine.routes }

  include ControllerHelper
  include IntelligentAssignment::PolicyHelper

  setup :activate_authlogic

  before do
    @account = Account.fetch_by_id(@account.id).make_current
    login_admin
    stub_private_api
    @account.features.route_iq.create
  end

  let(:assignment_policy_param) { assignment_policy_parameter }
  let(:policy) { create_assignment_policy(assignment_policy_param) }

  context '#create' do
    it 'should create' do
      post :create, params: construct_params(assignment_policy_param)[:params], as: :json
      expect(response.status).to eq(201)
    end
  end
  context '#update' do
    it 'should update with valid params' do
      put :update, params: construct_params(assignment_policy_param.merge({ id: policy.id }))[:params], as: :json
      expect(response.status).to eq(200)
    end

    it 'should get updated with the same name' do
      put :update, params: construct_params(assignment_policy_param.merge({ id: policy.id, name: policy.name }))[:params], as: :json
      expect(response.status).to eq(200)
    end
  end

  context '#show' do
    it 'should show with valid id' do
      get :show, params: construct_params({ id: policy.id, workspace_id: Workspace.current.try(:display_id)  })[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).keys).to include('meta')
    end
    it 'should return invalid id when the id is in-valid ' do
      bad_id = Random.rand(2)
      get :show, params: construct_params({ id: bad_id, workspace_id: Workspace.current.try(:display_id)  })[:params]
      expect(response).to have_http_status(404)
      match_json(request_error_pattern(:invalid_id, id: bad_id))
    end
  end

  context '#index' do
    it 'should index with valid params' do
      get :index, params: controller_params(workspace_id: Workspace.current.try(:display_id) )[:params]
      expect(response).to have_http_status(:ok)
    end

    it 'should return index with active items first' do
      create_assignment_policy(assignment_policy_parameter)
      create_assignment_policy(assignment_policy_parameter.merge(active: false))
      get :index, params: controller_params(workspace_id: Workspace.current.try(:display_id) )[:params]
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['policies'].first['active']).to be(true)
      expect(response.parsed_body['policies'].last['active']).to be(false)
    end

    it 'should return the index response the total number of entries' do
      total_entries = Workspace.current.assignment_policies.size
      get :index, params: controller_params(workspace_id: Workspace.current.try(:display_id) )[:params]
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['meta']['total_entries']).to be(total_entries)
    end

    it 'should return the index response with active items when active filter is present' do
      create_assignment_policy(assignment_policy_parameter.merge(active: true))
      total_entries = Workspace.current.assignment_policies.active.size
      get :index, params: controller_params(workspace_id: Workspace.current.try(:display_id), active: true)[:params]
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['meta']['total_entries']).to be(total_entries)
    end
  end

  context '#destroy' do
    it 'should destroy with valid id' do
      delete :destroy, params: controller_params({ id: policy.id, workspace_id: Workspace.current.try(:display_id)})[:params]
      expect(response).to have_http_status(:no_content)
    end
  end

  context 'filter' do
    it 'get condition fields for ticket' do
      get :filter_component_source_data,  params: controller_params({ modules: (%w[ticket requester]), workspace_id: Workspace.current.try(:display_id)})[:params]
      expect(response.status).to eq(200)
    end

    it 'should throw error if modules are not present' do
      get :filter_component_source_data,  params: controller_params({ modules: (%w[ticket]), workspace_id: Workspace.current.try(:display_id)})[:params]
      expect(response.status).to eq(400)
    end
  end

  context 'toggle' do
    it 'should toggle policy active state from false to true' do
      policy = create_assignment_policy(assignment_policy_parameter.merge(active: false))
      expect(policy.active).to be(false)
      put :toggle, params: construct_params({ id: policy.id, active: true, workspace_id: Workspace.current.try(:display_id) })[:params], as: :json
      policy.reload
      expect(policy.active).to be(true)
    end

    it 'should toggle policy active state from true to false' do
      policy = create_assignment_policy(assignment_policy_parameter.merge(active: true))
      expect(policy.active).to be(true)
      put :toggle, params: construct_params({ id: policy.id, active: false, workspace_id: Workspace.current.try(:display_id) })[:params], as: :json
      policy.reload
      expect(policy.active).to be(false)
    end
  end

  context '#preview' do
    let(:ticket) { Account.current.tickets.permissible(User.current).sample }

    it 'should preview assignment policy with ticket_id' do
      params_hash = { ticket_id: ticket.display_id.to_s, workspace_id: Workspace.current.try(:display_id), policy: assignment_policy_param }
      mock_response = {
        'filters' => { 'available' => { 'count' => 2 }, 'load' => { 'ids' => [1, 3] } },
        'selected_agent' => 1,
        'meta' => {
          'agents' => [{ 'id' => 1, 'available_bandwidth' => 550, 'limit' => 550 }]
        },
        'policy' => { 'availability' => true, 'load' => 1, 'skill' => 0 }
      }
      mock_find_agent_service = double('FindAgentService')
      allow(mock_find_agent_service).to receive(:call).and_return(mock_response.to_json)
      allow(IntelligentAssignment::RouteIq::FindAgentService).to receive(:new).and_return(mock_find_agent_service)

      post :preview, params: params_hash, as: :json
      expect(response.status).to eq(200)
    end

    it 'should handle policy failure and render error response' do
      params_hash = { ticket_id: 'abc', workspace_id: Workspace.current.try(:display_id), policy: assignment_policy_parameter }

      post :preview, params: params_hash, as: :json
      expect(response.status).to be_in([400, 422])
    end
  end

  context 'reorder_policies' do
    let(:policy1) { create_assignment_policy(assignment_policy_parameter.merge(position: 1, active: true)) }
    let(:policy2) { create_assignment_policy(assignment_policy_parameter.merge(position: 2, active: true)) }
    let(:policy3) { create_assignment_policy(assignment_policy_parameter.merge(position: 3, active: true)) }

    before do
      policy1
      policy2
      policy3
    end

    it 'should reorder policies successfully' do
      reorder_params = {
        reorderlist: { policy1.id.to_s => 3, policy2.id.to_s => 1, policy3.id.to_s => 2 },
        initial_items_position: { policy1.id.to_s => 1, policy2.id.to_s => 2, policy3.id.to_s => 3 },
        reordered_items: [policy1.id, policy2.id],
        workspace_id: Workspace.current.try(:display_id)
      }

      put :reorder_policies, params: construct_params(reorder_params)[:params], as: :json
      expect(response).to have_http_status(:no_content)

      policy1.reload
      policy2.reload
      policy3.reload

      expect(policy1.position).to eq(3)
      expect(policy2.position).to eq(1)
      expect(policy3.position).to eq(2)
    end

    it 'should return error for invalid reorder params' do
      reorder_params = {
        reorderlist: { policy1.id.to_s => 'invalid' },
        initial_items_position: { policy1.id.to_s => 1 },
        reordered_items: [policy1.id],
        workspace_id: Workspace.current.try(:display_id)
      }

      put :reorder_policies, params: construct_params(reorder_params)[:params], as: :json
      expect(response).to have_http_status(:bad_request)
    end

    it 'should handle empty reordered_items array' do
      reorder_params = {
        reorderlist: { policy1.id.to_s => 2, policy2.id.to_s => 1 },
        initial_items_position: { policy1.id.to_s => 1, policy2.id.to_s => 2 },
        reordered_items: [],
        workspace_id: Workspace.current.try(:display_id)
      }

      put :reorder_policies, params: construct_params(reorder_params)[:params], as: :json
      expect(response).to have_http_status(:no_content)

      policy1.reload
      policy2.reload

      expect(policy1.frontend_positions).to be_nil
      expect(policy2.frontend_positions).to be_nil
    end

    context 'with missing required params' do
      it 'should return error when reorderlist is missing' do
        reorder_params = {
          initial_items_position: { policy1.id.to_s => 1 },
          reordered_items: [policy1.id],
          workspace_id: Workspace.current.try(:display_id)
        }

        put :reorder_policies, params: construct_params(reorder_params)[:params], as: :json
        expect(response).to have_http_status(:bad_request)
      end

      it 'should return error when initial_items_position is missing' do
        reorder_params = {
          reorderlist: { policy1.id.to_s => 2 },
          reordered_items: [policy1.id],
          workspace_id: Workspace.current.try(:display_id)
        }

        put :reorder_policies, params: construct_params(reorder_params)[:params], as: :json
        expect(response).to have_http_status(:bad_request)
      end
    end
  end
end
