# frozen_string_literal: true
require 'spec_helper'
RSpec.describe PortalVersionsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include PortalVersionsHelpers
  before do
    setup
    stub_private_api
  end
  def request_params
    { version: '_', format: :json }
  end
  context 'Feature Check' do
    it 'when portal_desginer && customization && erm are enabled allow access' do
      allow_any_instance_of(PortalVersionsController).to receive(:check_privilege).and_return(false)
      allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(true)
      allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(true)
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(true)
      get(:show, params: construct_params(id: :draft)[:params])
      expect(response.status).to eq(200)
    end

    it 'when erm and customization are enabled && portal_desginer is not enabled allow access' do
      allow_any_instance_of(PortalVersionsController).to receive(:check_privilege).and_return(false)
      allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(true)
      allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(false)
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(true)
      allow_any_instance_of(PortalVersionsController).to receive(:portal).and_return(@account.main_portal)
      expect(@account.main_portal).to receive(:try_it_out!).once
      get(:show, params: construct_params(id: :draft)[:params])
      expect(response.status).to eq(200)
    end

    it 'when portal_desginer and customization are enabled && erm is not enabled allow access' do
      allow_any_instance_of(PortalVersionsController).to receive(:check_privilege).and_return(false)
      allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(false)
      allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(true)
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(true)
      get(:show, params: construct_params(id: :draft)[:params])
      expect(response.status).to eq(200)
    end

    it 'when customization is enabled && erm and portal_desginer are not enabled allow access' do
      allow_any_instance_of(PortalVersionsController).to receive(:check_privilege).and_return(false)
      allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(false)
      allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(false)
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(true)
      get(:show, params: construct_params(id: :draft)[:params])
      expect(response.status).to eq(200)
    end

    it 'when portal_desginer and erm enabled && customization is not enabled deny access' do
      allow_any_instance_of(PortalVersionsController).to receive(:check_privilege).and_return(false)
      allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(true)
      allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(true)
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(false)
      get(:show, params: construct_params(id: :draft)[:params])
      expect(response.status).to eq(403)
    end

    it 'when erm enabled && portal_desginer and customization are not enabled deny access' do
      allow_any_instance_of(PortalVersionsController).to receive(:check_privilege).and_return(false)
      allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(true)
      allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(false)
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(false)
      allow_any_instance_of(PortalVersionsController).to receive(:portal).and_return(@account.main_portal)
      expect(@account.main_portal).to receive(:try_it_out!).once
      get(:show, params: construct_params(id: :draft)[:params])
      expect(response.status).to eq(403)
    end

    it 'when portal_desginer is enabled && erm and customization is not enabled deny access' do
      allow_any_instance_of(PortalVersionsController).to receive(:check_privilege).and_return(false)
      allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(false)
      allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(true)
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(false)
      get(:show, params: construct_params(id: :draft)[:params])
      expect(response.status).to eq(403)
    end

    it 'when customization && erm && portal_desginer are not enabled deny access' do
      allow_any_instance_of(PortalVersionsController).to receive(:check_privilege).and_return(false)
      allow_any_instance_of(Account).to receive(:try_portal_designer_erm?).and_return(false)
      allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(false)
      allow_any_instance_of(Account).to receive(:features?).with(:layout_customization).and_return(false)
      get(:show, params: construct_params(id: :draft)[:params])
      expect(response.status).to eq(403)
    end

  end
end
