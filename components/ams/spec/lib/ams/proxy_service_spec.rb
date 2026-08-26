# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::ProxyService do

  context 'perform' do
    before do
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return('')
    end

    it 'should use app level JWT encoding for non account specific calls' do
      @account.features.alert_management.destroy
      Config.destroy_alert_management!
      Config.clear_cache_for(:alert_management)

      proxy = described_class.new({ account: {} }, Ams::Constants::CHANNEL_ENDPOINTS[:ams_account], :POST)
      headers = proxy.send(:header)
      type, auth_token = headers['Authorization'].split

      expect(type).to eq('Bearer')
      expect do
        JWT.decode(auth_token, AuthHelper.get_service_secret(:ams))
      end.not_to raise_error
    end

    it 'should use app level JWT encoding and add host in header for channel endpoint calls' do
      save_alert_config
      proxy = described_class.new({ }, format(Ams::Constants::CHANNEL_ENDPOINTS[:primary_alert], { id: rand(1..100) }), :GET)
      headers = proxy.send(:header)
      type, auth_token = headers['Authorization'].split

      expect(headers).to have_key('X-FW-ORIGINAL-DOMAIN')
      expect(type).to eq('Bearer')
      expect do
        JWT.decode(auth_token, AuthHelper.get_service_secret(:ams))
      end.not_to raise_error
    end

    it 'should not add current workspace_id in the header for account endpoint calls' do
      save_alert_config
      proxy = described_class.new({ }, format(Ams::Constants::CHANNEL_ENDPOINTS[:ams_account], { id: rand(1..100) }), :DELETE)
      headers = proxy.send(:header)

      expect(headers['X-ENV-WORKSPACE-ID']).to be_nil
    end

    it 'should add current workspace_id in the header' do
      save_alert_config
      proxy = described_class.new({ }, format(Ams::Constants::CHANNEL_ENDPOINTS[:primary_alert], { id: rand(1..100) }), :GET, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      headers = proxy.send(:header)

      expect(headers['X-ENV-WORKSPACE-ID']).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end

    it 'should add current X-FS-USER-WORKSPACE-IDS in the header' do
      save_alert_config
      proxy = described_class.new({ }, format(Ams::Constants::CHANNEL_ENDPOINTS[:primary_alert], { id: rand(1..100) }), :GET, { accessible_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] })
      headers = proxy.send(:header)

      expect(headers['X-FS-USER-WORKSPACE-IDS']).not_to be_nil
    end
  end
end
