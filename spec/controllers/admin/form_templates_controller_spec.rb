# frozen_string_literal: true

require 'spec_helper'

describe Admin::FormTemplatesController, type: :controller do
  include FreshserviceSdk::WorkspaceStrategies::ModuleConfig
  include WorkspacesHelper

  before do
    setup
    @account.features.form_templates.create
  end

  describe 'admin ticket templates' do
    context 'when account mode is msp', account_mode: :msp do
      let(:new_ws) { create_workspace }

      it 'should render the index page in global settings' do
        get :index, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        expect(response).to be_successful
        expect(assigns[:action]).to eq(:index)
        expect(assigns[:current_workspace].global?).to be_truthy
        expect(assigns[:resource]).to eq(:'admin/form_template')
        expect(response.body).to include("/ws/#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}/admin/ticket_templates")
      end

      it 'should render the index page in local settings' do
        get :index, params: { workspace_id: new_ws.display_id }
        expect(response).to be_successful
        expect(assigns[:action]).to eq(:index)
        expect(assigns[:resource]).to eq(:'admin/form_template')
        expect(response.body).to include("/ws/#{new_ws.display_id}/admin/ticket_templates")
      end
    end

    context 'when account mode is itsm' do
      it 'should not render the index page in global settings' do
        get :index, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        expect(response).to be_redirect
        expect(response.body).to redirect_to('/support/login')
      end

      it 'should render the index page in local settings' do
        get :index, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
        expect(response).to be_successful
        expect(assigns[:action]).to eq(:index)
        expect(assigns[:current_workspace].primary?).to be_truthy
        expect(assigns[:resource]).to eq(:'admin/form_template')
        expect(response.body).to include("/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/ticket_templates")
      end
    end
  end
end
