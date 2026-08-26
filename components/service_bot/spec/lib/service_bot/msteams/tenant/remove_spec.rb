# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Msteams::Tenant::Remove, type: :helper, account_mode: :msp do
  include IntegrationsHelper
  before(:each) do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    allow(ServiceBot::AiAgent::Services::ChannelMappingCleanupService).to receive(:new).and_return(
      instance_double(ServiceBot::AiAgent::Services::ChannelMappingCleanupService, call: nil)
    )
  end

  describe '#call' do
    context 'when tenant_id is provided' do
      let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let!(:installed_app) do
        create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams' })
      end
      let!(:integrated_resource) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } }
        })
      end

      it 'calls delete_specific_tenant when tenant_id is present' do
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: { tenant_id: tenant_id })
        expect(remover).to receive(:delete_specific_tenant)
        remover.call
      end
    end

    context 'when tenant_id is not provided' do
      let!(:installed_app) do
        create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams' })
      end

      it 'calls delete_msteams_app when tenant_id is nil' do
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: {})
        expect(remover).to receive(:delete_msteams_app)
        remover.call
      end
    end
  end

  describe '#delete_specific_tenant' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let!(:installed_app) do
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams' })
    end

    context 'when it is the last tenant' do
      let!(:integrated_resource) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } }
        })
      end

      it 'deletes the entire msteams app when only one tenant remains' do
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: { tenant_id: tenant_id })
        remover.send(:delete_specific_tenant)
        expect(Integrations::InstalledApplication.find_by(id: installed_app.id)).to be_nil
      end
    end

    context 'when there are multiple tenants' do
      let(:tenant_id1) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let(:tenant_id2) { 'c12f95bc-0e41-4484-8c72-cc51098e9731' }
      let!(:integrated_resource1) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id1,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id1, version: 'V7', channel_id: 1234 } }
        })
      end
      let!(:integrated_resource2) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id2,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id2, version: 'V7', channel_id: 1234 } }
        })
      end

      it 'only destroys the specific integrated_resource when multiple tenants exist' do
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: { tenant_id: tenant_id1 })
        remover.send(:delete_specific_tenant)
        expect(Integrations::InstalledApplication.find_by(id: installed_app.id)).to be_present
        expect(installed_app.integrated_resources.find_by(remote_integratable_id: tenant_id1)).to be_nil
        expect(installed_app.integrated_resources.find_by(remote_integratable_id: tenant_id2)).to be_present
      end
    end
  end

  describe '#delete_msteams_app' do
    let!(:installed_app) do
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams' })
    end

    it 'destroys the entire InstalledApplication record' do
      remover = ServiceBot::Msteams::Tenant::Remove.new(params: {})
      remover.send(:delete_msteams_app)
      expect(Integrations::InstalledApplication.find_by(id: installed_app.id)).to be_nil
    end
  end

  describe '#single_tenant?' do
    let!(:installed_app) do
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams' })
    end

    context 'when only one integrated_resource exists' do
      let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let!(:integrated_resource) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } }
        })
      end

      it 'returns true when there is only one tenant' do
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: { tenant_id: tenant_id })
        expect(remover.send(:single_tenant?)).to eq(true)
      end
    end

    context 'when multiple integrated_resources exist' do
      let(:tenant_id1) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
      let(:tenant_id2) { 'c12f95bc-0e41-4484-8c72-cc51098e9731' }
      let!(:integrated_resource1) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id1,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id1, version: 'V7', channel_id: 1234 } }
        })
      end
      let!(:integrated_resource2) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id2,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id2, version: 'V7', channel_id: 1234 } }
        })
      end

      it 'returns false when multiple tenants exist' do
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: { tenant_id: tenant_id1 })
        expect(remover.send(:single_tenant?)).to eq(false)
      end
    end
  end

  describe '#update_collaboration_config' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let(:different_tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9731' }
    let!(:collab_config) do
      ::Config.collaboration.config = ::Config.collaboration.config.deep_merge({ ms_teams: { enabled: true, tenant_id: tenant_id } })
      ::Config.collaboration.save!
      ::Config.collaboration
    end
    let!(:installed_app) do
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams' })
    end

    context 'when tenant_id matches collaboration config' do
      let!(:integrated_resource) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } }
        })
      end

      it 'disables collaboration and clears tenant_id when tenant matches' do
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: { tenant_id: tenant_id })
        remover.send(:update_collaboration_config)
        collab_config.reload
        expect(collab_config.config[:ms_teams][:enabled]).to eq(false)
        expect(collab_config.config[:ms_teams][:tenant_id]).to be_nil
      end
    end

    context 'when tenant_id does not match collaboration config' do
      let!(:integrated_resource) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: different_tenant_id,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: different_tenant_id, version: 'V7', channel_id: 1234 } }
        })
      end

      it 'does not update collaboration config when tenant_id does not match' do
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: { tenant_id: different_tenant_id })
        remover.send(:update_collaboration_config)
        collab_config.reload
        expect(collab_config.config[:ms_teams][:enabled]).to eq(true)
        expect(collab_config.config[:ms_teams][:tenant_id]).to be_present
      end
    end
  end

  describe 'ai agent channel mapping cleanup' do
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let(:cleanup_service) { instance_double(ServiceBot::AiAgent::Services::ChannelMappingCleanupService, call: nil) }
    let!(:installed_app) do
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams' })
    end

    context 'when a specific tenant is removed' do
      let!(:integrated_resource) do
        create_integrated_resource({
          installed_application_id: installed_app.id,
          remote_integratable_id: tenant_id,
          local_integratable_id: 1,
          local_integratable_type: 'MSTEAMS',
          account_id: @account.id,
          config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, version: 'V7', channel_id: 1234 } }
        })
      end

      it 'cleans up ai agent channel mappings for that tenant' do
        expect(ServiceBot::AiAgent::Services::ChannelMappingCleanupService).to receive(:new).with(
          channel_type: :MS_TEAMS, channel_instance_id: tenant_id
        ).and_return(cleanup_service)
        expect(cleanup_service).to receive(:call)
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: { tenant_id: tenant_id })
        remover.call
      end
    end

    context 'when the entire ms teams app is removed without tenant_id' do
      it 'cleans up all ms teams ai agent channel mappings' do
        expect(ServiceBot::AiAgent::Services::ChannelMappingCleanupService).to receive(:new).with(
          channel_type: :MS_TEAMS
        ).and_return(cleanup_service)
        expect(cleanup_service).to receive(:call)
        remover = ServiceBot::Msteams::Tenant::Remove.new(params: {})
        remover.call
      end
    end
  end
end
