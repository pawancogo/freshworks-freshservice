# frozen_string_literal: true
require_relative '../../spec_helper'
require 'spec_helper'

RSpec.describe WorkflowService::AlertAutomatorController do
  routes { WorkflowService::Engine.routes }
  setup :activate_authlogic
  include ::WorkspaceHelper

  before do
    login_admin
    @account.make_current
    @account.features.workflow.create
    @it_ws = Workspace.primary_workspace
  end

  describe 'GET #show' do
    it 'renders the show partial' do
      allow(@controller).to(receive(:check_privilege).and_return(true))
      get :show , format: 'html', params: controller_params(workspace_id: @it_ws.display_id, id: Faker::Number.number(digits: 3))[:params]
      expect(response).to be_successful
      response.should render_template 'admin/workflows/client_based/_index'
    end
  end

  describe 'GET #edit' do
    it 'renders the edit partial' do
      allow(@controller).to(receive(:check_privilege).and_return(true))
      get :edit , format: 'html', params: controller_params(workspace_id: @it_ws.display_id, id: Faker::Number.number(digits: 3))[:params]
      expect(response).to be_successful
      response.should render_template 'admin/workflows/client_based/_index'
    end
  end
end
