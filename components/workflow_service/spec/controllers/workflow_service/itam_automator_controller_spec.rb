# frozen_string_literal: true

require_relative '../../spec_helper'
require 'spec_helper'

RSpec.describe WorkflowService::ItamAutomatorController, type: :controller do
  routes { WorkflowService::Engine.routes }
  setup :activate_authlogic
  include ::WorkspaceHelper

  before do
    login_admin
    @account.make_current
    @it_ws = Workspace.primary_workspace
    allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
    allow(Account).to receive(:current).and_return(@account)
    allow(Asset::Services::AssetFieldChoices).to receive(:new).and_return(double(call: []))
    allow(controller).to receive(:get_wf_asset_placeholders).and_return([])
    allow(controller).to receive(:render)
  end

  describe 'GET #show' do
    it 'sets the correct instance variables and renders the partial' do
      get :show , format: 'html', params: controller_params(workspace_id: @it_ws.display_id, id: Faker::Number.number(digits: 3))[:params]
      expect(assigns(:show_page)).to eq(true)
      expect(assigns(:module_type)).to eq('asset')
      expect(response).to be_successful
      expect(controller).to have_received(:render).with(partial: 'admin/workflows/client_based/index')
    end
  end

  describe 'GET #edit' do
    it 'sets the correct instance variables and renders the partial' do
      get :edit , format: 'html', params: controller_params(workspace_id: @it_ws.display_id, id: Faker::Number.number(digits: 3))[:params]
      expect(assigns(:show_page)).to eq(false)
      expect(assigns(:module_type)).to eq('asset')
      expect(controller).to have_received(:render).with(partial: 'admin/workflows/client_based/index')
    end
  end

  describe '#load_data' do
    context 'when account has itam_powered_from_device42 enabled' do
      it 'sets asset-related instance variables' do
        expect(controller).to receive(:locations).and_return(['loc1'])
        expect(controller).to receive(:get_wf_asset_placeholders).and_return(['p1'])
        controller.send(:load_data)
        expect(assigns(:module_type)).to eq('asset')
        expect(assigns(:locations)).to eq(['loc1'])
        expect(assigns(:managed_by)).to eq([])
        expect(assigns(:managed_by_group)).to eq([])
        expect(assigns(:placeholders)).to eq(['p1'])
      end
    end

    context 'when account does not have itam_powered_from_device42' do
      before do
        allow(@account).to receive(:itam_powered_from_device42?).and_return(false)
        allow(Rails.application.routes.url_helpers).to receive(:workspaces_admin_automators_path).and_return('/workspaces/automators')
      end

      it 'sets flash error and redirects to automators path' do
        expect(controller).to receive(:redirect_to).with('/workspaces/automators#asset_automators')
        expect(controller).not_to receive(:locations)
        controller.send(:load_data)
        expect(flash[:error]).to eq(I18n.t('flash.workflow.edit_disabled'))
      end
    end
  end

  describe '#get_wf_asset_placeholders' do
    before do
      # remove or override stub defined globally
      allow(controller).to receive(:get_wf_asset_placeholders).and_call_original
    end
    it 'adds common, system date, and account url placeholders' do
      common_placeholders = %w[[AssetID] [AssetName]]
      expect(controller).to receive(:common_asset_wf_placeholders).and_return(common_placeholders)
      expect(controller).to receive(:add_system_date_iso_placeholder).with(common_placeholders)
      expect(controller).to receive(:add_account_url_placeholder).with(common_placeholders)
      result = controller.send(:get_wf_asset_placeholders)
      expect(result).to eq(common_placeholders)
    end
  end
end
