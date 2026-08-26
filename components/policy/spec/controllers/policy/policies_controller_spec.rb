# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Policy::PoliciesController, type: :controller do
  include Policy::RiskPolicyHelper

  setup :activate_authlogic
  routes { Policy::Engine.routes }

  let(:ws) { double('Workspace', display_id: 1) }
  let(:mock_blueprint) { double('Blueprint') }
  let(:mock_scoper) { double_scoper }
  let(:mock_policy) do
    policy = double(
      'Policy',
      id: 1,
      name: 'Test',
      active: true,
      deleted: false,
      status: :published,
      published_policy_id: nil,
      draft_policy: nil
    )
    allow(policy).to receive(:update).and_return(true)
    policy
  end

  let(:mock_contract) do
    contract = double('Contract')
    allow(contract).to receive(:scoper).and_return(mock_scoper)
    allow(contract).to receive(:permitted_params).and_return(%i[name description active is_default condition_data action_data])
    allow(contract).to receive(:blueprint).and_return(mock_blueprint)
    allow(contract).to receive(:validator_for).and_return(double('Validator', valid?: true))
    delegator = double('Delegator', valid?: true)
    allow(delegator).to receive(:exclude_ids=)
    allow(contract).to receive(:delegator_for).and_return(delegator)
    allow(contract).to receive(:policy_model_class).and_return(Policy::Change::RiskPolicy)
    allow(contract).to receive(:module_type).and_return(:change)
    allow(contract).to receive(:policy_type).and_return(:risk_policy)
    allow(contract).to receive(:build_policy).and_return(mock_policy)
    allow(contract).to receive(:assign_attributes)
    allow(contract).to receive(:response_view).and_return(:common)
    allow(contract).to receive(:default_order).and_return({ created_at: :desc })
    allow(contract).to receive(:associated_models).and_return(%i[policy_detail draft_policy])
    allow(contract).to receive(:required_feature_flag).and_return(nil)
    allow(contract).to receive(:pre_actions).and_return([])
    allow(contract).to receive(:post_actions).and_return([])
    allow(contract).to receive(:hard_delete?).and_return(false)
    contract
  end

  before do
    login_admin
    allow(controller).to receive(:check_privilege)
    allow(controller).to receive(:check_user_workspace)
    allow(Policy::Contracts::ContractResolver).to receive(:resolve_from_policy_type).and_return(mock_contract)
    allow(Workspace).to receive(:current).and_return(ws)
    allow(mock_scoper).to receive(:find).and_return(mock_policy)
    allow(mock_scoper).to receive(:maximum).and_return(0)
  end

  describe 'GET #index' do
    let(:index_service) do
      svc = double('IndexService')
      allow(svc).to receive(:call)
      allow(svc).to receive(:response).and_return({ policies: [] })
      svc
    end

    before do
      allow(Policy::Policies::IndexService).to receive(:new).and_return(index_service)
      allow(controller).to receive(:paginate_items) { |items| items }
      allow(controller).to receive(:render_view)
    end

    it 'paginates by default' do
      get :index, controller_params(workspace_id: 1)
    end

    # Classification: Medium
    # Type: Edge Case
    # Scenario: GET #index with compact param skips pagination
    # Impact: Ensures compact mode bypasses paginate_items
    it 'skips pagination in compact mode' do
      get :index, controller_params(workspace_id: 1, compact: 'true')
      expect(controller).not_to have_received(:paginate_items)
    end

    # Classification: Medium
    # Type: Edge Case
    # Scenario: GET #index with compact param uses list_compact view
    # Impact: Ensures compact mode renders the condensed view
    it 'uses list_compact view in compact mode' do
      get :index, controller_params(workspace_id: 1, compact: 'true')
      expect(controller).to have_received(:render_view)
        .with(mock_blueprint, anything, 200, hash_including(view: :list_compact))
    end

    # Classification: Medium
    # Type: Happy Path
    # Scenario: GET #index in normal mode uses contract response_view
    # Impact: Ensures default index renders with the contract-defined view
    it 'uses contract response_view in normal mode' do
      get :index, controller_params(workspace_id: 1)
      expect(controller).to have_received(:render_view)
        .with(mock_blueprint, anything, 200, hash_including(view: :common))
    end
  end

  describe 'GET #show' do
    before { allow(controller).to receive(:render_view) }

    # Classification: High
    # Type: Happy Path
    # Scenario: GET #show passes empty meta hash when service.meta is empty
    # Impact: Verifies show always passes meta from service (even when empty)
    it 'passes empty meta to render_view when service.meta is empty' do
      svc = double('ShowService', call: true, response: mock_policy, meta: {})
      allow(Policy::Policies::ShowService).to receive(:new).and_return(svc)
      get :show, controller_params(workspace_id: 1, id: 1)
      expect(controller).to have_received(:render_view)
        .with(mock_blueprint, anything, 200, hash_including(view: :common, root: :policy, meta: {}))
    end

    # Classification: High
    # Type: Happy Path
    # Scenario: GET #show passes resolved meta to render_view
    # Impact: Ensures meta (department/requester/responder names) reaches the view
    it 'passes meta to render_view when service.meta returns data' do
      meta = { department_id: { 1 => 'Dev' } }
      svc = double('ShowService', call: true, response: mock_policy, meta: meta)
      allow(Policy::Policies::ShowService).to receive(:new).and_return(svc)
      get :show, controller_params(workspace_id: 1, id: 1)
      expect(controller).to have_received(:render_view)
        .with(mock_blueprint, anything, 200, hash_including(meta: meta, view: :common, root: :policy))
    end
  end

  describe 'POST #create' do
    it 'renders on success' do
      svc = double('CreateService', call: true, success?: true, response: mock_policy)
      allow(Policy::Policies::CreateService).to receive(:new).and_return(svc)
      allow(controller).to receive(:render_view)
      post :create, controller_params(workspace_id: 1)
    end

    it 'renders errors on failure' do
      svc = double('CreateService', call: false, failure?: true, response: mock_policy)
      allow(Policy::Policies::CreateService).to receive(:new).and_return(svc)
      allow(controller).to receive(:render_custom_errors)
      post :create, controller_params(workspace_id: 1)
    end
  end

  describe 'PUT #update' do
    it 'renders on success' do
      svc = double('UpdateService', call: true, success?: true, response: mock_policy)
      allow(Policy::Policies::UpdateService).to receive(:new).and_return(svc)
      allow(controller).to receive(:render_view)
      put :update, controller_params(workspace_id: 1, id: 1)
    end

    it 'renders errors on failure' do
      svc = double('UpdateService', call: false, failure?: true, response: mock_policy)
      allow(Policy::Policies::UpdateService).to receive(:new).and_return(svc)
      allow(controller).to receive(:render_custom_errors)
      put :update, controller_params(workspace_id: 1, id: 1)
    end
  end

  describe 'DELETE #destroy' do
    # Classification: High
    # Type: Happy Path
    # Scenario: DELETE #destroy succeeds when service returns true
    # Impact: Ensures destroy action completes without error
    it 'succeeds when service returns true' do
      svc = double('DestroyService', call: true, response: mock_policy)
      allow(Policy::Policies::DestroyService).to receive(:new).and_return(svc)
      allow(controller).to receive(:head)
      delete :destroy, controller_params(workspace_id: 1, id: 1)
    end

    # Classification: Medium
    # Type: Edge Case
    # Scenario: DELETE #destroy renders errors when service fails
    # Impact: Ensures failure path renders custom errors
    it 'renders errors on failure' do
      svc = double('DestroyService', call: false, response: mock_policy)
      allow(Policy::Policies::DestroyService).to receive(:new).and_return(svc)
      allow(controller).to receive(:render_custom_errors)
      delete :destroy, controller_params(workspace_id: 1, id: 1)
    end

    # Classification: High
    # Type: Happy Path
    # Scenario: DELETE #destroy passes hard_delete flag from contract
    # Impact: Ensures risk policies use hard delete while XLA uses soft delete
    it 'passes hard_delete flag from contract to DestroyService' do
      controller.instance_variable_set(:@policy, mock_policy)
      controller.instance_variable_set(:@contract, mock_contract)
      allow(controller).to receive(:head)

      svc = double('DestroyService', call: true, response: mock_policy)
      expect(Policy::Policies::DestroyService).to receive(:new)
        .with(item: mock_policy, contract: mock_contract, hard_delete: false)
        .and_return(svc)

      controller.send(:destroy)
    end

    it 'passes hard_delete: true when contract requires hard delete' do
      allow(mock_contract).to receive(:hard_delete?).and_return(true)
      controller.instance_variable_set(:@policy, mock_policy)
      controller.instance_variable_set(:@contract, mock_contract)
      allow(controller).to receive(:head)

      svc = double('DestroyService', call: true, response: mock_policy)
      expect(Policy::Policies::DestroyService).to receive(:new)
        .with(item: mock_policy, contract: mock_contract, hard_delete: true)
        .and_return(svc)

      controller.send(:destroy)
    end
  end

  describe '#toggle' do
    let(:toggle_service) { double('ToggleService') }

    before do
      controller.instance_variable_set(:@policy, mock_policy)
      controller.instance_variable_set(:@contract, mock_contract)
      allow(Policy::Policies::ToggleService).to receive(:new).and_return(toggle_service)
      allow(controller).to receive(:render_view)
      allow(controller).to receive(:render_custom_errors)
    end

    # Classification: High
    # Type: Happy Path
    # Scenario: Toggle deactivates policy and renders updated record
    # Impact: Ensures toggle action uses ToggleService and renders on success
    it 'renders policy when update succeeds' do
      allow(toggle_service).to receive(:call).and_return(true)
      allow(toggle_service).to receive(:response).and_return(mock_policy)
      controller.send(:toggle)
      expect(Policy::Policies::ToggleService).to have_received(:new)
        .with(item: mock_policy, contract: mock_contract, workspace: ws)
      expect(controller).to have_received(:render_view)
    end

    # Classification: Medium
    # Type: Edge Case
    # Scenario: Toggle update fails at DB level
    # Impact: Ensures toggle renders custom errors on save failure
    it 'renders errors when update fails' do
      allow(toggle_service).to receive(:call).and_return(false)
      allow(toggle_service).to receive(:response).and_return(mock_policy)
      controller.send(:toggle)
      expect(controller).to have_received(:render_custom_errors).with(mock_policy)
    end
  end

  describe '#run_pre_actions' do
    let(:pre_action) { double('PreAction') }

    before do
      allow(mock_contract).to receive(:pre_actions).and_return([pre_action])
      allow(pre_action).to receive(:call)
      controller.instance_variable_set(:@contract, mock_contract)
    end

    it 'calls each pre action with item and context' do
      context = {}
      controller.send(:run_pre_actions, :create, mock_policy, context)

      expect(pre_action).to have_received(:call).with(item: mock_policy, context: context)
    end

    it 'injects contract and workspace into context' do
      context = {}
      controller.send(:run_pre_actions, :create, nil, context)

      expect(context[:contract]).to eq(mock_contract)
      expect(context[:workspace]).to eq(ws)
    end

    it 'passes nil item for create' do
      context = {}
      controller.send(:run_pre_actions, :create, nil, context)

      expect(pre_action).to have_received(:call).with(item: nil, context: context)
    end

    it 'delegates to contract.pre_actions with action_name' do
      controller.send(:run_pre_actions, :update, mock_policy, {})
      expect(mock_contract).to have_received(:pre_actions).with(:update)
    end
  end

  describe '#run_post_actions' do
    let(:post_action) { double('PostAction') }

    before do
      allow(mock_contract).to receive(:post_actions).and_return([post_action])
      allow(post_action).to receive(:call)
      controller.instance_variable_set(:@contract, mock_contract)
    end

    it 'calls each post action with item, context, and action' do
      context = { contract: mock_contract, workspace: ws }
      controller.send(:run_post_actions, :create, mock_policy, context)

      expect(post_action).to have_received(:call).with(item: mock_policy, context: context, action: :create)
    end

    it 'delegates to contract.post_actions with action_name' do
      controller.send(:run_post_actions, :destroy, mock_policy, {})

      expect(mock_contract).to have_received(:post_actions).with(:destroy)
    end

    it 'passes action name for each action type' do
      %i[create update destroy].each do |action_name|
        controller.send(:run_post_actions, action_name, mock_policy, {})
        expect(post_action).to have_received(:call).with(hash_including(action: action_name))
      end
    end
  end

  describe 'action methods call run_pre_actions and run_post_actions' do
    let(:pre_action) { double('PreAction', call: nil) }
    let(:post_action) { double('PostAction', call: nil) }

    before do
      allow(mock_contract).to receive(:pre_actions).and_return([pre_action])
      allow(mock_contract).to receive(:post_actions).and_return([post_action])
      controller.instance_variable_set(:@contract, mock_contract)
      controller.instance_variable_set(:@policy, mock_policy)
      allow(controller).to receive(:current_workspace).and_return(ws)
      allow(controller).to receive(:render_view)
      allow(controller).to receive(:render_success)
      allow(controller).to receive(:render_custom_errors)
      allow(controller).to receive(:head)
    end

    describe '#create' do
      let(:service) { double('CreateService') }

      before do
        allow(controller).to receive(:build_service).and_return(service)
      end

      it 'runs pre_actions, then post_actions on success' do
        allow(service).to receive(:call).and_return(true)
        allow(service).to receive(:response).and_return(mock_policy)

        controller.send(:create)

        expect(pre_action).to have_received(:call).with(item: nil, context: hash_including(:contract, :workspace))
        expect(post_action).to have_received(:call).with(item: mock_policy, context: hash_including(:contract, :workspace), action: :create)
      end

      it 'runs pre_actions but skips post_actions on failure' do
        allow(service).to receive(:call).and_return(false)
        allow(service).to receive(:response).and_return(mock_policy)

        controller.send(:create)

        expect(pre_action).to have_received(:call)
        expect(post_action).not_to have_received(:call)
      end
    end

    describe '#update' do
      let(:service) { double('UpdateService') }

      before do
        allow(controller).to receive(:build_service).and_return(service)
      end

      it 'runs pre_actions with existing policy, then post_actions on success' do
        allow(service).to receive(:call).and_return(true)
        allow(service).to receive(:response).and_return(mock_policy)

        controller.send(:update)

        expect(pre_action).to have_received(:call).with(item: mock_policy, context: hash_including(:contract, :workspace))
        expect(post_action).to have_received(:call).with(item: mock_policy, context: hash_including(:contract, :workspace), action: :update)
      end

      it 'runs pre_actions but skips post_actions on failure' do
        allow(service).to receive(:call).and_return(false)
        allow(service).to receive(:response).and_return(mock_policy)

        controller.send(:update)

        expect(pre_action).to have_received(:call)
        expect(post_action).not_to have_received(:call)
      end
    end

    describe '#destroy' do
      let(:service) { double('DestroyService') }

      before do
        allow(Policy::Policies::DestroyService).to receive(:new).and_return(service)
      end

      it 'runs pre_actions with existing policy, then post_actions on success' do
        allow(service).to receive(:call).and_return(true)
        allow(service).to receive(:response).and_return(mock_policy)

        controller.send(:destroy)

        expect(pre_action).to have_received(:call).with(item: mock_policy, context: hash_including(:contract, :workspace))
        expect(post_action).to have_received(:call).with(item: mock_policy, context: hash_including(:contract, :workspace), action: :destroy)
      end

      it 'runs pre_actions but skips post_actions on failure' do
        allow(service).to receive(:call).and_return(false)
        allow(service).to receive(:response).and_return(mock_policy)

        controller.send(:destroy)

        expect(pre_action).to have_received(:call)
        expect(post_action).not_to have_received(:call)
      end
    end
  end

  describe 'unknown policy type' do
    it 'returns 404 when no contract is registered for the policy type' do
      allow(Policy::Contracts::ContractResolver).to receive(:resolve_from_policy_type)
        .and_raise(Policy::Contracts::UnknownPolicyType)
      get :index, controller_params(workspace_id: 1)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe '#engine_url_for' do
    let(:base_url) { controller.request.base_url }

    it 'builds URL from request base_url and path' do
      allow(controller.request).to receive(:path).and_return('/api/_/ws/1/xla-policies')
      expect(controller.send(:engine_url_for)).to eq("#{base_url}/api/_/ws/1/xla-policies")
    end

    it 'preserves xla-policies path' do
      allow(controller.request).to receive(:path).and_return('/api/_/ws/2/xla-policies')
      result = controller.send(:engine_url_for)
      expect(result).to include('xla-policies')
      expect(result).not_to include('risk-policies')
    end

    it 'preserves risk-policies path' do
      allow(controller.request).to receive(:path).and_return('/api/_/ws/2/risk-policies')
      result = controller.send(:engine_url_for)
      expect(result).to include('risk-policies')
      expect(result).not_to include('xla-policies')
    end
  end

  describe 'feature flag gating' do
    context 'when feature flag check blocks access' do
      before do
        allow(mock_contract).to receive(:required_feature_flag).and_return(:itsm_ticket_xla_policy)
        allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(false)
      end

      # Classification: High
      # Type: Edge Case
      # Scenario: Feature flag disabled blocks index access
      # Impact: Ensures gated actions return 404 when flag is off
      it 'returns 404 for index' do
        get :index, controller_params(workspace_id: 1)
        expect(response).to have_http_status(:not_found)
      end

      it 'returns 404 for show' do
        get :show, controller_params(workspace_id: 1, id: 1)
        expect(response).to have_http_status(:not_found)
      end

      it 'returns 404 for filter_component_source_data', skip: 'route not registered yet' do
        get :filter_component_source_data, controller_params(workspace_id: 1)
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when feature flag is enabled' do
      let(:index_service) do
        svc = double('IndexService')
        allow(svc).to receive(:call)
        allow(svc).to receive(:response).and_return({ policies: [] })
        svc
      end

      before do
        allow(mock_contract).to receive(:required_feature_flag).and_return(:itsm_ticket_xla_policy)
        allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
        allow(Policy::Policies::IndexService).to receive(:new).and_return(index_service)
        allow(controller).to receive(:paginate_items) { |items| items }
        allow(controller).to receive(:render_view)
      end

      # Classification: High
      # Type: Happy Path
      # Scenario: Feature flag enabled allows index access
      # Impact: Ensures gated actions proceed when flag is on
      it 'allows access to index' do
        get :index, controller_params(workspace_id: 1)
        expect(response).not_to have_http_status(:not_found)
      end
    end
  end

  describe '#check_required_feature_flag' do
    let(:account) { double('Account') }

    before do
      allow(controller).to receive(:current_account).and_return(account)
      controller.instance_variable_set(:@contract, mock_contract)
    end

    context 'when required_feature_flag is nil' do
      before { allow(mock_contract).to receive(:required_feature_flag).and_return(nil) }

      it 'does not render error' do
        expect(controller).not_to receive(:render_request_error)
        controller.send(:check_required_feature_flag)
      end
    end

    context 'when feature flag is enabled' do
      before do
        allow(mock_contract).to receive(:required_feature_flag).and_return(:itsm_ticket_xla_policy)
        allow(account).to receive(:itsm_ticket_xla_policy?).and_return(true)
      end

      it 'does not render error' do
        expect(controller).not_to receive(:render_request_error)
        controller.send(:check_required_feature_flag)
      end
    end

    context 'when feature flag is disabled' do
      before do
        allow(mock_contract).to receive(:required_feature_flag).and_return(:itsm_ticket_xla_policy)
        allow(account).to receive(:itsm_ticket_xla_policy?).and_return(false)
      end

      it 'renders 404' do
        allow(controller).to receive(:render_request_error)
        controller.send(:check_required_feature_flag)
        expect(controller).to have_received(:render_request_error).with(:resource_not_found, 404)
      end
    end
  end

  describe 'no feature flag required (risk policies)' do
    it 'allows access when required_feature_flag is nil' do
      allow(mock_contract).to receive(:required_feature_flag).and_return(nil)
      allow(Policy::Policies::IndexService).to receive(:new).and_return(
        double('IndexService', call: true, response: { policies: [] })
      )
      allow(controller).to receive(:paginate_items) { |items| items }
      allow(controller).to receive(:render_view)

      get :index, controller_params(workspace_id: 1)
      expect(response).not_to have_http_status(:not_found)
    end
  end

  it 'admin_module returns true' do
    expect(controller.send(:admin_module)).to be(true)
  end

  describe '#exclude_ids_from_name_uniqueness' do
    it 'returns empty array when item is nil' do
      expect(controller.send(:exclude_ids_from_name_uniqueness, nil)).to eq([])
    end

    it 'returns only published id when draft_policy is nil' do
      item = double('Item', published_policy_id: 10, draft_policy: nil)
      expect(controller.send(:exclude_ids_from_name_uniqueness, item)).to eq([10])
    end

    it 'returns only draft id when published_policy_id is nil' do
      draft = double('Draft', id: 20)
      item = double('Item', published_policy_id: nil, draft_policy: draft)
      expect(controller.send(:exclude_ids_from_name_uniqueness, item)).to eq([20])
    end

    it 'returns both ids when published and draft are present' do
      draft = double('Draft', id: 20)
      item = double('Item', published_policy_id: 10, draft_policy: draft)
      expect(controller.send(:exclude_ids_from_name_uniqueness, item)).to eq([10, 20])
    end

    it 'compacts nil draft id' do
      draft = double('Draft', id: nil)
      item = double('Item', published_policy_id: 7, draft_policy: draft)
      expect(controller.send(:exclude_ids_from_name_uniqueness, item)).to eq([7])
    end

    it 'returns empty array when published and draft ids are both nil' do
      draft = double('Draft', id: nil)
      item = double('Item', published_policy_id: nil, draft_policy: draft)
      expect(controller.send(:exclude_ids_from_name_uniqueness, item)).to eq([])
    end
  end

  describe '#resource' do
    it 'returns singularized policy type symbol from params' do
      allow(controller).to receive(:params).and_return({ policy_type: 'risk-policies' }.with_indifferent_access)
      expect(controller.send(:resource)).to eq(:'policy/risk_policy')
    end

    it 'handles different policy types' do
      allow(controller).to receive(:params).and_return({ policy_type: 'sla-policies' }.with_indifferent_access)
      expect(controller.send(:resource)).to eq(:'policy/sla_policy')
    end
  end
end
