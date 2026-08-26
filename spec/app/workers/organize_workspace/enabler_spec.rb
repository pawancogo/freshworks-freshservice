# frozen_string_literal: false
require 'spec_helper'
RSpec.describe OrganizeWorkspace::Enabler do
  context 'when there are active instances in cloned_instances' do
    it 'updates the step name to EnableFeature when cloned_instances are present' do
      allow_any_instance_of(Account).to receive(:instance_management_feature_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_return(false)
      allow_any_instance_of(Account).to receive(:current_instance).and_return(nil)
      allow_any_instance_of(Account).to receive_message_chain(:cloned_instances, :other_active_instances, :present?).and_return(true)
      account_service_spy = spy('MigrationService::AccountService')
      allow(MigrationService::AccountService).to receive(:new).and_return(account_service_spy)
      worker = OrganizeWorkspace::Enabler.new
      worker.perform(nil)
      expect(account_service_spy).to have_received(:perform).with([MigrationService::Steps::OrganizeWs::EnableFeature]).exactly(1).times
    end

    it 'updates the step name to EnableFeature when cloned_instances are not present and if its a sandbox instance' do
      allow_any_instance_of(Account).to receive(:instance_management_feature_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_return(false)
      allow_any_instance_of(Account).to receive_message_chain(:current_instance, :cloned?).and_return(true)
      allow_any_instance_of(Account).to receive_message_chain(:cloned_instances, :other_active_instances, :present?).and_return(false)
      account_service_spy = spy('MigrationService::AccountService')
      allow(MigrationService::AccountService).to receive(:new).and_return(account_service_spy)
      worker = OrganizeWorkspace::Enabler.new
      worker.perform({})
      expect(account_service_spy).to have_received(:perform).with([MigrationService::Steps::OrganizeWs::EnableFeature]).exactly(1).times
    end

    it 'does not update the step name if cloned instances are not present' do
      allow_any_instance_of(Account).to receive(:instance_management_feature_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_return(false)
      allow_any_instance_of(Account).to receive_message_chain(:cloned_instances, :other_active_instances, :present?).and_return(false)
      account_service_spy = spy('MigrationService::AccountService')
      allow(MigrationService::AccountService).to receive(:new).and_return(account_service_spy)
      worker = OrganizeWorkspace::Enabler.new
      worker.perform(nil)
      expect(account_service_spy).to have_received(:perform).with([MigrationService::Steps::OrganizeWs::ApiNamePopulator,
                                                                   MigrationService::Steps::OrganizeWs::ClearCache,
                                                                   MigrationService::Steps::OrganizeWs::PopulateImConfiguration,
                                                                   MigrationService::Steps::OrganizeWs::EnableFeature]).exactly(1).times
    end
  end
end
