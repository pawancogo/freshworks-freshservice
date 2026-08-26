# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Msteams::CurrentTenant, type: :helper do
  include IntegrationsHelper
  before(:each) do
    @account.make_current
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
  end
  let!(:installed_app) do
    create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
  end

  describe '#remote_integratable_id', account_mode: :msp do
    before do
    end

    context 'when tenant_id is provided and current_tenant is present' do
      let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let!(:integrated_resource) do
        create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id } } })
      end

      it 'returns the remote_integratable_id from the tenant resource when current_tenant is present' do
        current_tenant = ServiceBot::Msteams::CurrentTenant.new(tenant_id: tenant_id)
        expect(current_tenant.remote_integratable_id).to eq(tenant_id)
      end
    end

    context 'when tenant_id is provided and current_tenant is not present' do
      it 'returns nil when current_tenant is not present' do
        allow_any_instance_of(Account).to receive(:msteams_app).and_return(nil)
        current_tenant = ServiceBot::Msteams::CurrentTenant.new
        expect(current_tenant.remote_integratable_id).to be_nil
      end
    end
  end

  describe '#virtual_agent_enabled?' do
    context 'when ml_suggestions is enabled in configs' do
      before do
        installed_app.configs = installed_app.configs.deep_merge({ inputs: { ml_suggestions: true } })
        installed_app.save!
        allow_any_instance_of(Account).to receive(:msteams_app).and_return(installed_app)
      end

      it 'returns true when ml_suggestions is true in inputs hash' do
        current_tenant = ServiceBot::Msteams::CurrentTenant.new
        expect(current_tenant.virtual_agent_enabled?).to eq(true)
      end
    end

    context 'when ml_suggestions is disabled' do
      before do
        installed_app.configs = installed_app.configs.deep_merge({ inputs: { ml_suggestions: false } })
        installed_app.save!
        allow_any_instance_of(Account).to receive(:msteams_app).and_return(installed_app)
      end

      it 'returns false/nil when ml_suggestions is not set' do
        current_tenant = ServiceBot::Msteams::CurrentTenant.new
        expect(current_tenant.virtual_agent_enabled?).to be_falsey
      end
    end
  end

  describe '#configs' do
    context 'when current_tenant is present' do
      before do
        installed_app.configs = installed_app.configs.deep_merge({ inputs: { version: 'V7', channel_id: 1234 } })
        installed_app.save!
        allow_any_instance_of(Account).to receive(:msteams_app).and_return(installed_app)
      end

      it 'returns configs with indifferent access' do
        expected_configs = { inputs: { version: 'V7', channel_id: 1234 } }.with_indifferent_access
        current_tenant = ServiceBot::Msteams::CurrentTenant.new
        expect(current_tenant.configs).to eq(expected_configs)
      end
    end

    context 'when current_tenant is blank' do
      before do
        allow_any_instance_of(Account).to receive(:msteams_app).and_return(nil)
      end

      it 'returns empty hash when current_tenant is nil' do
        allow_any_instance_of(Account).to receive(:msteams_app).and_return(nil)
        current_tenant = ServiceBot::Msteams::CurrentTenant.new
        expect(current_tenant.configs).to eq({})
      end
    end
  end
end
