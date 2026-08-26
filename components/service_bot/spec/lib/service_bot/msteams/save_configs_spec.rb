# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Msteams::SaveConfigs, type: :helper do
  include IntegrationsHelper
  before(:each) do
    @account.make_current
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_create).and_return(:true)
  end

  describe '#integrated_resource' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let(:params) { { 'channel_unique_id' => tenant_id } }

    context 'when integrated_resource exists' do
      let!(:installed_app) do
        create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
      end
      let!(:integrated_resource) do
        create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } } })
      end

      it 'returns existing TenantResource when integrated_resource already exists' do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(installed_app)
        save_configs = ServiceBot::Msteams::SaveConfigs.new(params: params)
        result = save_configs.send(:integrated_resource)

        expect(result).to be_a(ServiceBot::Msteams::TenantResource)
        expect(result.remote_integratable_id).to eq(tenant_id)
      end
    end

    context 'when integrated_resource does not exist' do
      let!(:installed_app) do
        create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
      end

      it 'creates a new tenant when integrated_resource does not exist' do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(installed_app)
        tenant_add_instance = instance_double(ServiceBot::Msteams::Tenant::Add)
        expect(ServiceBot::Msteams::Tenant::Add).to receive(:new).with(params: params).and_return(tenant_add_instance)
        expect(tenant_add_instance).to receive(:call)

        save_configs = ServiceBot::Msteams::SaveConfigs.new(params: params)
        save_configs.send(:integrated_resource)
      end
    end
  end

  describe '#integrated_resource_exists?' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let(:params) { { 'channel_unique_id' => tenant_id } }

    context 'when integrated_resource exists for the tenant' do
      let!(:installed_app) do
        create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
      end
      let!(:integrated_resource) do
        create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } } })
      end

      it 'returns true' do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(installed_app)
        save_configs = ServiceBot::Msteams::SaveConfigs.new(params: params)
        expect(save_configs.send(:integrated_resource_exists?)).to be true
      end
    end

    context 'when integrated_resource does not exist' do
      let!(:installed_app) do
        create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
      end

      it 'returns false' do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(installed_app)
        save_configs = ServiceBot::Msteams::SaveConfigs.new(params: params)
        expect(save_configs.send(:integrated_resource_exists?)).to be false
      end
    end

    context 'when installed_app does not exist' do
      it 'returns false' do
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(nil)
        save_configs = ServiceBot::Msteams::SaveConfigs.new(params: params)
        expect(save_configs.send(:integrated_resource_exists?)).to be false
      end
    end
  end

  describe '#create_bot' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let(:params) { { 'channel_unique_id' => tenant_id } }

    it 'calls ServiceBot::Msteams::Tenant::Add to create a new tenant' do
      tenant_add_instance = instance_double(ServiceBot::Msteams::Tenant::Add)
      expect(ServiceBot::Msteams::Tenant::Add).to receive(:new).with(params: params).and_return(tenant_add_instance)
      expect(tenant_add_instance).to receive(:call)
      save_configs = ServiceBot::Msteams::SaveConfigs.new(params: params)
      save_configs.send(:create_tenant)
    end
  end
end
