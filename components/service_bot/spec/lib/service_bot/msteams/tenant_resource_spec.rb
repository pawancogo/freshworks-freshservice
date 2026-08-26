# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Msteams::TenantResource, type: :helper do
  include IntegrationsHelper
  before(:each) do
    @account.make_current
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_create).and_return(:true)
  end
  let!(:installed_app) do
    create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams' })
  end

  describe '.all' do
    context 'when msteams app exists with integrated resources' do
      let(:tenant_id1) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let(:tenant_id2) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let!(:integrated_resource1) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id1,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id1 } }
        })
      end
      let!(:integrated_resource2) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id2,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id2 } }
        })
      end

      it 'returns all tenant resources for the account' do
        tenants = ServiceBot::Msteams::TenantResource.all
        expect(tenants.length).to eq(2)
        expect(tenants).to all(be_a(ServiceBot::Msteams::TenantResource))
      end
    end

    context 'when msteams app does not exist' do
      it 'returns empty array when msteams_app is nil' do
        allow_any_instance_of(Account).to receive(:msteams_app).and_return(nil)
        expect(ServiceBot::Msteams::TenantResource.all).to eq([])
      end
    end
  end

  describe '.where' do
    context 'when filtering by tenant_ids' do
      let(:tenant_id1) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let!(:integrated_resource1) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id1,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id1 } }
        })
      end

      it 'returns only tenants matching the specified tenant_ids' do
        tenants = ServiceBot::Msteams::TenantResource.where(tenant_ids: [tenant_id1])
        expect(tenants.length).to eq(1)
        expect(tenants.first.remote_integratable_id).to eq(tenant_id1)
      end
    end

    context 'when msteams app does not exist' do
      it 'returns empty array when msteams_app is nil' do
        allow_any_instance_of(Account).to receive(:msteams_app).and_return(nil)
        expect(ServiceBot::Msteams::TenantResource.where(tenant_ids: ['tenant-1'])).to eq([])
      end
    end
  end

  describe '#initialize with explicit resource' do
    it 'uses the provided resource instead of querying msteams_app' do
      resource = instance_double(Integrations::IntegratedResource, config_data: { inputs: { version: 'V3' } })
      tenant = ServiceBot::Msteams::TenantResource.new(resource: resource)

      expect(tenant.configs).to eq({ inputs: { version: 'V3' } })
    end
  end

  describe '#feature_configs' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let!(:integrated_resource) do
      create_integrated_resource({
        installed_application_id: installed_app.id,
        remote_integratable_id: tenant_id,
        local_integratable_id: 1,
        local_integratable_type: 'MSTEAMS',
        account_id: @account.id,
        config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id } }
      })
    end

    it 'returns feature configs for the tenant using tenant_id' do
      tenant = ServiceBot::Msteams::TenantResource.new(tenant_id: tenant_id)
      feature_configs = instance_double(ServiceBot::Msteams::FeatureConfigs)
      expect(ServiceBot::Msteams::FeatureConfigs).to receive(:new).with(params: { tenant_id: tenant_id }).and_return(feature_configs)
      expect(feature_configs).to receive(:call)
      tenant.feature_configs
    end
  end

  describe '#auth_required' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let!(:integrated_resource) do
      create_integrated_resource({
        installed_application_id: installed_app.id,
        remote_integratable_id: tenant_id,
        local_integratable_id: 1,
        local_integratable_type: 'MSTEAMS',
        account_id: @account.id,
        config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id } }
      })
    end

    it 'checks if upgrade is needed using CurrentTenant' do
      tenant = ServiceBot::Msteams::TenantResource.new(tenant_id: tenant_id)
      current_tenant = instance_double(ServiceBot::Msteams::CurrentTenant)
      expect(ServiceBot::Msteams::CurrentTenant).to receive(:new).with(tenant_id: tenant_id).and_return(current_tenant)
      expect(current_tenant).to receive(:msteams_upgrade_needed?).and_return(true)
      expect(tenant.auth_required).to eq(true)
    end
  end

  describe '#msteams_rsc_supported' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let!(:integrated_resource) do
      create_integrated_resource({
        installed_application_id: installed_app.id,
        remote_integratable_id: tenant_id,
        local_integratable_id: 1,
        local_integratable_type: 'MSTEAMS',
        account_id: @account.id,
        config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id } }
      })
    end

    it 'checks if RSC is supported using CurrentTenant' do
      tenant = ServiceBot::Msteams::TenantResource.new(tenant_id: tenant_id)
      current_tenant = instance_double(ServiceBot::Msteams::CurrentTenant)
      expect(ServiceBot::Msteams::CurrentTenant).to receive(:new).with(tenant_id: tenant_id).and_return(current_tenant)
      expect(current_tenant).to receive(:msteams_rsc_supported?).and_return(true)
      expect(tenant.msteams_rsc_supported).to eq(true)
    end
  end

  describe '#notification_supported?' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let!(:integrated_resource) do
      create_integrated_resource({
        installed_application_id: installed_app.id,
        remote_integratable_id: tenant_id,
        local_integratable_id: 1,
        local_integratable_type: 'MSTEAMS',
        account_id: @account.id,
        config_data: { inputs: { msteams_setup_completed: true, agent_updated: true, tenant_id: tenant_id } }
      })
    end

    it 'checks if a specific notification type is enabled' do
      tenant = ServiceBot::Msteams::TenantResource.new(tenant_id: tenant_id)
      expect(tenant.notification_supported?(options: { type: :agent_notification }, config_name: :ticket_assigned)).to be_truthy
    end
  end

  describe 'delegation methods' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let!(:integrated_resource) do
      create_integrated_resource({
        installed_application_id: installed_app.id,
        remote_integratable_id: tenant_id,
        local_integratable_id: 1,
        local_integratable_type: 'MSTEAMS',
        account_id: @account.id,
        config_data: { inputs: { msteams_setup_completed: true, agent_updated: true, tenant_id: tenant_id } }
      })
    end

    it 'delegates method calls to the underlying resource' do
      tenant = ServiceBot::Msteams::TenantResource.new(tenant_id: tenant_id)
      expect(tenant.remote_integratable_id).to eq(tenant_id)
    end

    it 'responds to missing methods if resource responds to them' do
      tenant = ServiceBot::Msteams::TenantResource.new(tenant_id: tenant_id)
      expect(tenant.respond_to?(:config_data)).to be true
    end

    it 'raises NoMethodError when calling method that resource does not respond to' do
      tenant = ServiceBot::Msteams::TenantResource.new(tenant_id: tenant_id)
      expect { tenant.test_method }.to raise_error(NoMethodError)
    end
  end
end
