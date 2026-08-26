# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::MultiplePortalsController, type: :controller do
  setup :activate_authlogic

  describe '#assign_workspaces', account_mode: :msp do
    let(:portal) do
      Portal.create!(
        name: Faker::Lorem.words(number: 1).join,
        account_id: @account.id,
        portal_url: "#{SecureRandom.hex(8)}.example.invalid"
      )
    end
    let(:workspace_ids) { [42, 99] }

    before do
      log_in(@agent)
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({ status: true })
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow(Account).to receive(:current).and_return(@account)
      allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
      controller.instance_variable_set(:@multiple_portal, portal)
      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(product: { portal_attributes: { workspaces: workspace_ids } })
      )
    end

    context 'when MSP account' do
      before do
        allow(WorkspaceStrategies::Helpers::AccountSignup).to receive(:fetch).with('msp_account?').and_return(true)
      end

      it 'assigns portal workspaces from params' do
        expect(portal).to receive(:workspaces=).with(workspace_ids)
        controller.send(:assign_workspaces)
      end
    end

    context 'when non-MSP account' do
      before do
        allow(WorkspaceStrategies::Helpers::AccountSignup).to receive(:fetch).with('msp_account?').and_return(false)
      end

      it 'assigns global workspace' do
        expect(portal).to receive(:workspaces=).with([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
        controller.send(:assign_workspaces)
      end
    end

    it 'no-ops when mee_multiple_portals_erm? is false' do
      allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(false)
      expect(portal).not_to receive(:workspaces=)
      controller.send(:assign_workspaces)
    end
  end
end
