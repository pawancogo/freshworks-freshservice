# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::DeleteAccountService do
  before(:each) do
    allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return('')
  end

  context '#perform' do
    it 'should delete account and config' do
      save_alert_config
      @account.features.alert_management.destroy
      @account.reset_feature_from_cache_variable
      Ams::DeleteAccountService.new.perform({ ams_config: ::Config.alert_management_config(Workspace.current.id), account_id: @account.id })
      ::Config.clear_cache_for(:alert_management)
      expect(::Config.alert_management(Workspace.current)).to be_nil
      expect(::Config.send(:get_from_cache, :alert_management)).to be_nil
    end
  end

  describe '#delete_config' do
    let(:account) { Account.current }
    let(:workspace) { account.workspaces.create(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

    before do
      Config.alert_management(workspace)
      allow(Account).to receive(:current).and_return(account)
    end

    it 'deletes all alert management configs and clear cache from the config' do
      Ams::DeleteAccountService.new.perform({ ams_config: ::Config.alert_management_config(Workspace.current.id), account_id: @account.id })
      expect(Config.where(config_type: ::Config::TYPES[:alert_management])).to be_empty
      expect(::Config.send(:get_from_cache, :alert_management)).to be_nil
    end

    context 'when account current is nil' do
      it 'will not destroy config' do
        config = ::Config.alert_management_config(Workspace.current.display_id)
        allow(Account).to receive(:current).and_return(nil)
        expect(::Config).not_to receive(:unscoped_config)
        Ams::DeleteAccountService.new.perform({ ams_config: config, account_id: nil })
      end
    end

    context 'when workspace cannot be made current' do
      it 'does not destroy the config' do
        expect(Config.alert_management(workspace)).not_to receive(:destroy)
        Ams::DeleteAccountService.new.perform({ ams_config: ::Config.alert_management_config(workspace.id), account_id: account.id })
      end
    end
  end
end
