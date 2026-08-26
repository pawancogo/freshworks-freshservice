# frozen_string_literal: true

require_relative '../../../spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

describe Ocs::Channel::EmailTemplatesController, type: :controller do
  routes { Ocs::Engine.routes }
  include(::Channel::Internal::AuthHelper)
  let(:account) { @account.make_current }
  let(:workspace) { Account.current.workspaces.primary_workspace }
  let(:template_type) { Itil::EmailNotificationConstants::OCS_EP_NOTIFICATION }
  let(:email_template) { workspace.email_notifications.find_by(notification_type: template_type) }

  before do
    setup
    stub_private_api
    @account.features.oncall_scheduling.create
    @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
  end

  describe '#show' do
    context 'when Workspace.single_workspace_mode is true' do
      before do
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        allow(account.workspaces).to receive(:primary_workspace).and_return(workspace)
      end

      it 'renders the email notification template for the primary workspace' do
        get :show, construct_params({ notification_type: template_type, workspace_id: workspace.display_id })
        expect(response).to have_http_status(:success)
        expect(assigns(:item)).to eq(email_template)
      end
    end

    context 'when Workspace.single_workspace_mode is false and workspaceId is provided' do
      before do
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      end

      it 'renders the email notification template for the specified workspace' do
        get :show, construct_params({ notification_type: template_type, workspace_id: workspace.display_id })
        expect(response).to have_http_status(:success)
        expect(assigns(:item)).to eq(email_template)
      end

      it 'renders 404 if the email notification template is not found' do
        get :show, construct_params({ notification_type: Faker::Number.number(digits: 6), workspace_id: workspace.display_id })
      end
    end
  end
end
