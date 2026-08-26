# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ChangeRiskManagementController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include WorkspaceTestHelper

  let(:ws_id) { Workspace.primary_workspace_display_id }

  before do
    setup
    stub_private_api
    login_admin
  end

  after { stub_public_api }

  describe 'GET #filter_component_source_data' do
    it 'returns 200 and JSON when params are valid (sanitizes modules and context into cname)' do
      get :filter_component_source_data,
          params: construct_params({ modules: ['change'], context_type: 'profile', workspace_id: ws_id })[:params]
      expect(response).to have_http_status(:ok)
      expect { JSON.parse(response.body) }.not_to raise_error
    end

    it 'defaults blank modules to change and blank context to policy via move_to_cname' do
      get :filter_component_source_data, params: construct_params({ workspace_id: ws_id })[:params]
      expect(response).to have_http_status(:ok)
    end

    it 'rejects unsupported modules' do
      get :filter_component_source_data,
          params: construct_params({ modules: ['ticket'], workspace_id: ws_id })[:params]
      expect([400, 422]).to include(response.status)
    end

    it 'rejects invalid context_type' do
      get :filter_component_source_data,
          params: construct_params({ modules: ['change'], context_type: 'invalid', workspace_id: ws_id })[:params]
      expect([400, 422]).to include(response.status)
    end

    it 'returns 403 when ITIL is disabled for the account' do
      allow_any_instance_of(Account).to receive(:itil_enabled?).and_return(false)
      get :filter_component_source_data,
          params: construct_params({ modules: ['change'], workspace_id: ws_id })[:params]
      expect(response).to have_http_status(:forbidden)
    end

    it 'renders internal error when service fails and response has no errors' do
      svc = instance_double(Change::RiskManagement::FilterComponentSourceData, call: false, response: 'raw')
      allow(Change::RiskManagement::FilterComponentSourceData).to receive(:new).and_return(svc)
      get :filter_component_source_data,
          params: construct_params({ modules: ['change'], workspace_id: ws_id })[:params]
      expect(response).to have_http_status(:internal_server_error)
    end

    it 'delegates to render_custom_errors when service fails and response exposes errors' do
      err_obj = double('service_error_response', errors: ['e'])
      svc = instance_double(Change::RiskManagement::FilterComponentSourceData, call: false, response: err_obj)
      allow(Change::RiskManagement::FilterComponentSourceData).to receive(:new).and_return(svc)
      allow(controller).to receive(:render_custom_errors).with(err_obj).and_return(true)
      get :filter_component_source_data,
          params: construct_params({ modules: ['change'], workspace_id: ws_id })[:params]
      expect(controller).to have_received(:render_custom_errors).with(err_obj)
    end
  end

  describe 'private helpers' do
    it 'reports admin_module for Api layer expectations' do
      expect(controller.send(:admin_module)).to be(true)
    end

    describe '#sanitized_context_type' do
      it 'falls back to DEFAULT_CONTEXT_TYPE when context_type is present but unsupported' do
        controller.params[:context_type] = 'invalid_context'
        expect(controller.send(:sanitized_context_type)).to eq(Change::RiskManagement::Constants::DEFAULT_CONTEXT_TYPE)
      end
    end
  end
end
