# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Channel::Msteams, type: :unit do
  let(:account) { Account.current }
  let(:channel_mappings_cache) { {} }
  let(:ai_agents_cache) { {} }

  let(:channel_handler) do
    described_class.new(account, channel_mappings_cache, ai_agents_cache)
  end

  before do
    account.make_current
  end

  describe '#channel_type' do
    it 'returns MS_TEAMS' do
      expect(channel_handler.send(:channel_type)).to eq('MS_TEAMS')
    end
  end

  describe '#multi_instance?' do
    it 'returns false' do
      expect(channel_handler.send(:multi_instance?)).to be false
    end
  end

  describe '#installed?' do
    context 'when msteams app is installed' do
      before do
        allow(account).to receive(:msteams_app).and_return(double('MsteamsApp'))
      end

      it 'returns true' do
        expect(channel_handler.send(:installed?)).to be true
      end
    end

    context 'when msteams app is not installed' do
      before do
        allow(account).to receive(:msteams_app).and_return(nil)
      end

      it 'returns false' do
        expect(channel_handler.send(:installed?)).to be false
      end
    end
  end

  describe '#instances' do
    let(:tenant) do
      double('Tenant', id: 1,
             configs: { inputs: { tenant_name: 'ACME Corp', tenant_id: 'uuid-123' } }.with_indifferent_access)
    end

    context 'when integrated_resources exist' do
      before do
        allow(ServiceBot::Msteams::TenantResource).to receive(:all).and_return([tenant])
      end

      it 'returns tenants from TenantResource' do
        expect(channel_handler.send(:instances)).to eq([tenant])
      end

      it 'caches the result' do
        channel_handler.send(:instances)
        channel_handler.send(:instances)
        expect(ServiceBot::Msteams::TenantResource).to have_received(:all).once
      end
    end

    context 'when no integrated_resources exist' do
      let(:msteams_app) do
        double('InstalledApplication', id: 42,
               configs: { inputs: { tenant_id: 'single-tenant-uuid' } }.with_indifferent_access)
      end

      before do
        allow(ServiceBot::Msteams::TenantResource).to receive(:all).and_return([])
        allow(account).to receive(:msteams_app).and_return(msteams_app)
      end

      it 'falls back to msteams installed application' do
        expect(channel_handler.send(:instances)).to eq([msteams_app])
      end

      it 'uses tenant_id from installed_application configs' do
        instances = channel_handler.send(:instances)
        expect(channel_handler.send(:instance_id, instances.first)).to eq('single-tenant-uuid')
      end
    end
  end

  describe '#instance_id' do
    context 'when tenant has tenant_id in configs' do
      let(:tenant) do
        double('Tenant', id: 1,
               configs: { inputs: { tenant_id: 'uuid-abc-123' } }.with_indifferent_access)
      end

      it 'returns tenant_id from configs' do
        expect(channel_handler.send(:instance_id, tenant)).to eq('uuid-abc-123')
      end
    end

    context 'when tenant has string-keyed tenant_id in configs' do
      let(:tenant) do
        double('Tenant', id: 1,
               configs: { 'inputs' => { 'tenant_id' => 'uuid-def-456' } })
      end

      it 'returns tenant_id using indifferent access' do
        expect(channel_handler.send(:instance_id, tenant)).to eq('uuid-def-456')
      end
    end

    context 'when tenant has no tenant_id in configs' do
      let(:tenant) { double('Tenant', id: 42, configs: { inputs: {} }) }

      it 'falls back to id' do
        expect(channel_handler.send(:instance_id, tenant)).to eq('42')
      end
    end

    context 'when tenant has nil configs' do
      let(:tenant) { double('Tenant', id: 99, configs: nil) }

      it 'falls back to id' do
        expect(channel_handler.send(:instance_id, tenant)).to eq('99')
      end
    end

    context 'when tenant configs is not a hash' do
      let(:tenant) { double('Tenant', id: 55, configs: 'invalid') }

      it 'falls back to id' do
        expect(channel_handler.send(:instance_id, tenant)).to eq('55')
      end
    end
  end

  describe '#instance_name' do
    context 'when tenant has name in configs' do
      let(:tenant) do
        double('Tenant', id: 1,
               configs: { inputs: { tenant_name: 'ACME Corp', tenant_id: 'uuid-123' } }.with_indifferent_access)
      end

      it 'returns tenant_name from configs' do
        expect(channel_handler.send(:instance_name, tenant)).to eq('ACME Corp')
      end
    end

    context 'when tenant has no name in configs' do
      let(:tenant) do
        double('Tenant', id: 1,
               configs: { inputs: { tenant_id: 'uuid-123' } }.with_indifferent_access)
      end

      it 'returns tenant_id as fallback' do
        expect(channel_handler.send(:instance_name, tenant)).to eq('uuid-123')
      end
    end

    context 'when tenant has nil configs' do
      let(:tenant) { double('Tenant', id: 99, configs: nil) }

      it 'returns id as fallback' do
        expect(channel_handler.send(:instance_name, tenant)).to eq('99')
      end
    end

    context 'when falling back to installed_application without tenant_id' do
      let(:installed_app) { double('InstalledApplication', id: 42, configs: {}) }

      it 'returns id as string' do
        expect(channel_handler.send(:instance_name, installed_app)).to eq('42')
      end
    end
  end

  describe '#extra_instance_fields' do
    let(:tenant) do
      double('Tenant', id: 1,
             configs: { inputs: { tenant_name: 'ACME', tenant_id: 'uuid-123' } }.with_indifferent_access)
    end

    context 'when CurrentTenant.new raises' do
      before do
        allow(ServiceBot::Msteams::CurrentTenant).to receive(:new).and_raise(StandardError.new('tenant lookup failed'))
      end

      it 'returns upgrade_available false' do
        expect(channel_handler.send(:extra_instance_fields, tenant)).to eq({ upgrade_available: false })
      end

      it 'logs a warning' do
        expect(Rails.logger).to receive(:warn).with(
          a_string_including('Error checking upgrade_available for msteams tenant', 'MS_TEAMS', 'tenant lookup failed')
        )
        channel_handler.send(:extra_instance_fields, tenant)
      end
    end
  end

  describe '#extra_instance_fields' do
    let(:tenant) do
      double('Tenant', id: 1,
             configs: { inputs: { tenant_id: 'uuid-123' } }.with_indifferent_access)
    end

    context 'when CurrentTenant raises an error' do
      before do
        allow(ServiceBot::Msteams::CurrentTenant).to receive(:new).and_raise(StandardError, 'connection timeout')
      end

      it 'returns upgrade_available false' do
        result = channel_handler.send(:extra_instance_fields, tenant)
        expect(result).to eq({ upgrade_available: false })
      end
    end
  end

  describe '#build_channel' do
    let(:tenant) do
      double('Tenant', id: 1,
             configs: { inputs: { tenant_name: 'ACME', tenant_id: 'uuid-123' } }.with_indifferent_access)
    end

    let(:current_tenant) { instance_double(ServiceBot::Msteams::CurrentTenant, msteams_upgrade_needed?: false, virtual_agent_enabled?: true) }

    before do
      allow(account).to receive(:msteams_app).and_return(double('MsteamsApp'))
      allow(ServiceBot::Msteams::TenantResource).to receive(:all).and_return([tenant])
      allow(ServiceBot::Msteams::CurrentTenant).to receive(:new).and_return(current_tenant)
    end

    it 'returns correct structure' do
      result = channel_handler.build_channel

      expect(result[:type]).to eq('ms_teams')
      expect(result[:multi_instance]).to be false
      expect(result[:installed]).to be true
      expect(result[:va_enabled]).to be true
    end

    it 'returns va_enabled from installed msteams application config' do
      allow(current_tenant).to receive(:virtual_agent_enabled?).and_return(false)

      result = channel_handler.build_channel

      expect(result[:va_enabled]).to be false
    end

    context 'when not installed' do
      before do
        allow(account).to receive(:msteams_app).and_return(nil)
      end

      it 'returns not_installed status with empty instances' do
        result = channel_handler.build_channel

        expect(result[:installed]).to be false
        expect(result[:instances]).to eq([])
      end
    end

    context 'when installed but no integrated_resources' do
      let(:msteams_app) do
        double('InstalledApplication', id: 42,
               configs: { inputs: { tenant_id: 'single-tenant-uuid' } }.with_indifferent_access)
      end

      before do
        allow(account).to receive(:msteams_app).and_return(msteams_app)
        allow(ServiceBot::Msteams::TenantResource).to receive(:all).and_return([])
      end

      it 'uses installed_application as the instance' do
        result = channel_handler.build_channel

        expect(result[:installed]).to be true
        expect(result[:instances]).not_to be_empty
      end
    end
  end
end
