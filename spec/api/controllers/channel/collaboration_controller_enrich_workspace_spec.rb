# frozen_string_literal: true

require 'rspec'
require 'spec_helper'

RSpec.describe Channel::CollaborationController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include UsersHelper
  include AgentHelper
  include TicketHelper

  before { setup }

  let(:dummy_state) { 'some_random_state' }
  let(:dummy_redirect_url) { 'https://example.com/redirect' }

  def setup
    super
    login_admin
    allow_any_instance_of(Account).to receive(:msteams_app).and_return(true)
    allow_any_instance_of(Account).to receive(:slack_app).and_return(true)
  end

  context 'oauth call for slack' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end

    it 'should enrich workspace_id from collaboration config when not provided in params' do
      collab_workspace_id = 'T0AQH5LUZSL'
      collaboration_config = double('Config', config: { slack: { enabled: true, workspace_id: collab_workspace_id } })
      allow(::Config).to receive(:collaboration).and_return(collaboration_config)
      allow_any_instance_of(IntegrationServices::Services::Freshchannel::InstallTokenGenerator).to receive(:call).and_return(dummy_state)

      get :oauth, params: request_params.merge({ redirect_url: dummy_redirect_url, tool: 'slack' })

      expect(response).to have_http_status(:found)
      expect(controller.params[:workspace_id]).to eq(collab_workspace_id)
    end
  end
end
