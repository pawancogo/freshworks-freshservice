# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ams::SyncAccountService, type: :service do
  PAYLOAD_KEY = {
    account_id: :ref_account_id,
    name: :name,
    system_user_id: :system_user_id,
    freshid_org_uid: :freshid_org_uid,
    full_domain: :external_domain
  }.freeze

  let(:current_account) { @account }
  let(:workspace) { current_account.workspaces.primary_workspace }
  let(:service) { described_class.new }
  let(:response_body) { { id: 123, secret: 'xyz', url: 'example.com', workspace_ids: ['123'] }.to_json }
  let(:mock_response) { double('Response', code: 200, body: response_body) }

  before do
    allow(Account).to receive(:current).and_return(current_account)
    allow(Ams::ProxyService).to receive(:new).and_return(double(perform: mock_response))
  end

  describe '#perform' do
    context 'when alert management is enabled' do
      before { allow(Ams).to receive(:enabled_in_current_account?).and_return(true) }

      it 'does not proceed' do
        expect(service).not_to receive(:enable_alert_automator)
        expect(service).not_to receive(:register)
        service.perform
      end
    end

    context 'when it_workspaces is empty' do
      before do
        allow(service).to receive(:it_workspaces).and_return([])
        allow(Ams).to receive(:enabled_in_current_account?).and_return(false)
      end

      it 'does not proceed' do
        expect(service).not_to receive(:enable_alert_automator)
        expect(service).not_to receive(:register)
        service.perform
      end
    end

    context 'when it_workspaces are present' do
      before do
        allow(service).to receive(:it_workspaces).and_return([workspace])
        allow(Ams).to receive(:enabled_in_current_account?).and_return(false)
      end

      it 'calls enable_alert_automator and register' do
        expect(service).to receive(:enable_alert_automator)
        expect(service).to receive(:register)
        service.perform
      end
    end
  end

  describe '#register' do
    context 'when the response code is 200' do
      it 'calls save_config' do
        expect(service).to receive(:save_config)
        service.send(:register)
      end
    end

    context 'when the response code is not 200' do
      let(:mock_response) { double('Response', code: 500, body: '{"error": "Internal Server Error"}') }

      it 'does not call save_config' do
        expect(service).not_to receive(:save_config)
        service.send(:register)
      end
    end

    context 'when an exception is raised' do
      before { allow(Ams::ProxyService).to receive(:new).and_raise(RestClient::Exception.new('Test Exception')) }

      it 'logs the error' do
        expect(NewRelic::Agent).to receive(:notice_error)
        service.send(:register)
      end
    end
  end

  describe '#it_workspaces' do
    it 'filters workspaces correctly' do
      expect(service.send(:it_workspaces)).to eq(current_account.workspaces)
    end
  end

  describe '#payload' do
    context 'when Ams.account_config is blank' do
      before { allow(Ams).to receive(:account_config).and_return(nil) }

      it 'includes the account payload' do
        expect(service.send(:payload)[:account]).to eq(service.send(:account_payload))
      end
    end

    context 'when Ams.account_config is not blank' do
      before { allow(Ams).to receive(:account_config).and_return('some_config') }

      it 'does not include the account payload' do
        expect(service.send(:payload)).not_to have_key(:account)
      end
    end

    context 'when flags are present' do
      before { allow(service).to receive(:ams_temp_flags).and_return({ feature_flag: true }) }

      it 'includes the flags' do
        expect(service.send(:payload)[:flags]).to eq({ feature_flag: true })
      end
    end

    context 'when no flags are present' do
      before { allow(service).to receive(:ams_temp_flags).and_return(nil) }

      it 'does not include the flags key' do
        expect(service.send(:payload)).not_to have_key(:flags)
      end
    end

    context 'when sandbox account is present' do
      before do
        allow(service).to receive(:sandbox_account?).and_return(true)
        cloned_instance = FactoryBot.create(:cloned_instance)
        allow(current_account).to receive(:current_instance).and_return(cloned_instance)
        allow(cloned_instance).to receive(:cloned?).and_return(true)
      end

      it 'includes the sandbox payload with parent_ref_account_id' do
        expect(service.send(:payload)[:sandbox]).to eq({ sandbox_account: true, parent_ref_account_id: current_account.current_instance.parent_account_id })
      end
    end

    context 'when sandbox account is not present' do
      before { allow(service).to receive(:sandbox_account?).and_return(false) }

      it 'does not include the sandbox flag' do
        expect(service.send(:payload)).not_to have_key(:sandbox)
      end
    end
  end

  describe '#sandbox_account?' do
    it 'returns true if the account is a sandbox account' do
      cloned_instance = FactoryBot.create(:cloned_instance)
      allow(current_account).to receive(:current_instance).and_return(cloned_instance)
      allow(cloned_instance).to receive(:cloned?).and_return(true)
      expect(service.send(:sandbox_account?)).to be_truthy
    end

    it 'returns false if the account is not a sandbox account' do
      allow(current_account).to receive(:current_instance).and_return(nil)
      expect(service.send(:sandbox_account?)).to be_falsey
    end
  end

  describe '#enable_alert_automator' do
    context 'when alert automator is disabled' do
      it 'enables alert automator' do
        expect(current_account).to receive(:enable_alert_automator!)
        service.send(:enable_alert_automator)
      end
    end

    context 'when alert automator is already enabled' do
      before { allow(current_account).to receive(:alert_automator?).and_return(true) }

      it 'does not enable alert automator' do
        expect(current_account).not_to receive(:enable_alert_automator!)
        service.send(:enable_alert_automator)
      end
    end
  end

  describe '#workspace_ams_config_exist?' do
    context 'when workspace.ams_enabled? is true' do
      before { allow(workspace).to receive(:ams_enabled?).and_return(true) }

      it 'returns true' do
        expect(service.send(:workspace_ams_config_exist?, workspace)).to be true
      end
    end

    context 'when workspace.ams_enabled? is false' do
      before { allow(workspace).to receive(:ams_enabled?).and_return(false) }

      it 'returns false' do
        expect(service.send(:workspace_ams_config_exist?, workspace)).to be false
      end
    end
  end

  describe '#parsed_response' do
    it 'parses the JSON and deep symbolizes the keys' do
      service.instance_variable_set(:@response, mock_response)
      expect(service.send(:parsed_response)).to eq(id: 123, secret: 'xyz', url: 'example.com', workspace_ids: ['123'])
    end
  end

  describe '#save_config' do
    let(:response_body) do
      {
        id: 123,
        secret: 'xyz',
        url: 'https://example.com',
        workspace_ids: %w[123 456]
      }.to_json
    end
    let(:mock_response) { double('Response', body: response_body) }
    let(:current_workspace) { double('Workspace', make_current: true) }

    before do
      service.instance_variable_set(:@response, mock_response)
      allow(Workspace).to receive(:current).and_return(current_workspace)
      allow(Config).to receive(:alert_management=)
    end

    context 'when workspace is present' do
      before do
        allow(current_account).to receive(:workspaces_from_cache_by_display_ids).and_return({
          '123' => workspace,
          '456' => nil
        })
      end

      it 'processes only non-blank workspaces' do
        expect(workspace).to receive(:make_current)
        expect(Config).to receive(:alert_management=).with({
          ams_account_id: 123,
          secret: 'xyz',
          url: 'https://example.com',
          workspace: workspace
        })
        service.send(:save_config)
      end

      it 'skips processing for blank workspaces' do
        expect(Config).to receive(:alert_management=).once
        service.send(:save_config)
      end
    end

    context 'when current_workspace is present' do
      it 'calls make_current on current_workspace' do
        expect(current_workspace).to receive(:make_current)
        service.send(:save_config)
      end
    end

    context 'when current_workspace is nil' do
      before do
        allow(Workspace).to receive(:current).and_return(nil)
      end

      it 'does not call make_current' do
        expect(current_workspace).not_to receive(:make_current)
        service.send(:save_config)
      end
    end
  end

  describe '#account_payload' do
    before do
      allow(current_account).to receive(:organisation).and_return(double('Org', org_uid: 'ORG123'))
    end

    context 'when organisation is present' do
      it 'includes freshid_org_uid in the payload' do
        expect(service.send(:account_payload)).to include(
          PAYLOAD_KEY[:freshid_org_uid] => 'ORG123'
        )
      end

      it 'includes freshid_org_uid in payload even with nil organization' do
        allow(current_account).to receive(:organisation).and_return(nil)
        expect(described_class.new.send(:account_payload)).to include(:freshid_org_uid)
      end
    end
  end
end
