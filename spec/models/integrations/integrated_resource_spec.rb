# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/controllers/integrations/service_bot/slack_installation_helper'))

describe Integrations::IntegratedResource do
  include SlackInstallationHelper
  include IntegrationsHelper

  before(:each) do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(true)
  end

  let(:test_application) do
    Integrations::Application.find_by(name: 'test_ir_app') ||
      FactoryBot.create(:application,
                        name: 'test_ir_app',
                        display_name: 'Test IR App',
                        listing_order: 98,
                        application_type: 'application',
                        options: {})
  end

  let(:test_installed_app) do
    Integrations::InstalledApplication.find_by(application_id: test_application.id, account_id: @account.id) ||
      Integrations::InstalledApplication.create!(
        application_id: test_application.id,
        account_id: @account.id,
        configs: { inputs: { 'api_key' => 'test' } }
      )
  end

  describe '.createResource' do
    it 'creates an integrated resource with valid params' do
      test_installed_app # ensure installed app exists in DB before lookup
      params = {
        integrated_resource: {
          local_integratable_id: 1,
          local_integratable_type: 'issue-tracking-ticket',
          remote_integratable_id: 'REMOTE-1',
          account: @account,
          config_data: { 'url' => 'https://example.com' }
        },
        'application_id' => test_application.id
      }

      ir = described_class.createResource(params)

      expect(ir).to be_persisted
      expect(ir.remote_integratable_id).to eq('REMOTE-1')
      expect(ir.config_data).to eq({ 'url' => 'https://example.com' })
      expect(ir.installed_application).to eq(test_installed_app)
    end

    it 'uses Account.current when no account is provided' do
      test_installed_app # ensure installed app exists in DB before lookup
      params = {
        integrated_resource: {
          local_integratable_id: 2,
          local_integratable_type: 'issue-tracking-ticket',
          remote_integratable_id: 'REMOTE-2',
          config_data: nil
        },
        'application_id' => test_application.id
      }

      ir = described_class.createResource(params)

      expect(ir).to be_persisted
      expect(ir.installed_application).to eq(test_installed_app)
    end

    it 'returns nil when integrated_resource params are blank after cleanup' do
      params = {
        integrated_resource: {
          config_data: { 'key' => 'val' },
          error: 'something'
        },
        'application_id' => test_application.id
      }

      result = described_class.createResource(params)

      expect(result).to be_nil
    end
  end

  describe '.get_resource' do
    let!(:existing_ir) do
      described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'GET-1',
        local_integratable_id: 10,
        local_integratable_type: 'Helpdesk::Ticket',
        account_id: @account.id
      )
    end

    it 'finds an existing integrated resource' do
      params = {
        integrated_resource: {
          account: @account,
          local_integratable_id: 10,
          local_integratable_type: 'issue-tracking-ticket'
        },
        'application_id' => test_application.id
      }

      result = described_class.get_resource(params)

      expect(result).to eq(existing_ir)
    end

    it 'returns nil when resource_params is blank' do
      result = described_class.get_resource({ integrated_resource: nil, 'application_id' => test_application.id })

      expect(result).to be_nil
    end

    it 'returns nil when local_integratable_id is blank' do
      params = {
        integrated_resource: {
          account: @account,
          local_integratable_id: nil,
          local_integratable_type: 'issue-tracking-ticket'
        },
        'application_id' => test_application.id
      }

      expect(described_class.get_resource(params)).to be_nil
    end

    it 'returns nil when application_id is blank' do
      params = {
        integrated_resource: {
          account: @account,
          local_integratable_id: 10,
          local_integratable_type: 'issue-tracking-ticket'
        },
        'application_id' => nil
      }

      expect(described_class.get_resource(params)).to be_nil
    end

    it 'returns nil when installed_app is not found' do
      params = {
        integrated_resource: {
          account: @account,
          local_integratable_id: 10,
          local_integratable_type: 'issue-tracking-ticket'
        },
        'application_id' => 999_999
      }

      expect(described_class.get_resource(params)).to be_nil
    end
  end

  describe '.delete_resource_by_remote_integratable_id' do
    let!(:ir_to_delete) do
      described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'DEL-REMOTE-1',
        local_integratable_id: 20,
        local_integratable_type: 'Helpdesk::Ticket',
        account_id: @account.id
      )
    end

    it 'deletes resources matching remote_integratable_id and account' do
      params = {
        integrated_resource: {
          'remote_integratable_id' => 'DEL-REMOTE-1',
          account: @account.id
        }
      }

      expect do
        described_class.delete_resource_by_remote_integratable_id(params)
      end.to change { described_class.where(remote_integratable_id: 'DEL-REMOTE-1').count }.by(-1)
    end

    it 'does not delete anything when remote_integratable_id does not match' do
      params = {
        integrated_resource: {
          'remote_integratable_id' => 'NON-EXISTENT',
          account: @account.id
        }
      }

      expect do
        described_class.delete_resource_by_remote_integratable_id(params)
      end.not_to(change { described_class.count })
    end
  end

  describe '.deleteResource' do
    let!(:ir_to_delete) do
      described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'DEL-1',
        local_integratable_id: 30,
        local_integratable_type: 'Helpdesk::Ticket',
        account_id: @account.id
      )
    end

    it 'deletes the resource by id and account' do
      params = {
        integrated_resource: {
          id: ir_to_delete.id,
          account: @account.id
        }
      }

      expect do
        described_class.deleteResource(params)
      end.to change { described_class.where(id: ir_to_delete.id).count }.by(-1)
    end

    it 'does not delete when params are blank' do
      params = { integrated_resource: nil }

      expect do
        described_class.deleteResource(params)
      end.not_to(change { described_class.count })
    end

    it 'does not delete when id does not match any resource for the account' do
      params = {
        integrated_resource: {
          id: 999_999,
          account: @account.id
        }
      }

      expect do
        described_class.deleteResource(params)
      end.not_to(change { described_class.count })
    end
  end

  describe '#application_name' do
    let!(:ir) do
      described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'APP-NAME-1',
        local_integratable_id: 40,
        local_integratable_type: 'Helpdesk::Ticket',
        account_id: @account.id
      )
    end

    it 'returns the name of the associated application' do
      expect(ir.application_name).to eq('test_ir_app')
    end
  end

  describe '#to_liquid' do
    let!(:ir) do
      described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'LIQUID-1',
        local_integratable_id: 50,
        local_integratable_type: 'Helpdesk::Ticket',
        account_id: @account.id
      )
    end

    it 'returns a hash with remote_integratable_id and id' do
      result = ir.to_liquid

      expect(result).to eq({
        'remote_integratable_id' => 'LIQUID-1',
        'id' => ir.id
      })
    end
  end

  describe '#set_integratable_type (before_create callback)' do
    it 'maps issue-tracking-ticket to Helpdesk::Ticket' do
      ir = described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'MAP-1',
        local_integratable_id: 60,
        local_integratable_type: 'issue-tracking-ticket',
        account_id: @account.id
      )

      expect(ir.local_integratable_type).to eq('Helpdesk::Ticket')
    end

    it 'maps issue-tracking-problem to Itil::Problem' do
      ir = described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'MAP-2',
        local_integratable_id: 61,
        local_integratable_type: 'issue-tracking-problem',
        account_id: @account.id
      )

      expect(ir.local_integratable_type).to eq('Itil::Problem')
    end

    it 'maps issue-tracking-change to Itil::Change' do
      ir = described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'MAP-3',
        local_integratable_id: 62,
        local_integratable_type: 'issue-tracking-change',
        account_id: @account.id
      )

      expect(ir.local_integratable_type).to eq('Itil::Change')
    end

    it 'maps issue-tracking-release to Itil::Release' do
      ir = described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'MAP-4',
        local_integratable_id: 63,
        local_integratable_type: 'issue-tracking-release',
        account_id: @account.id
      )

      expect(ir.local_integratable_type).to eq('Itil::Release')
    end

    it 'preserves unmapped types as-is' do
      ir = described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'MAP-5',
        local_integratable_id: 64,
        local_integratable_type: 'CUSTOM_TYPE',
        account_id: @account.id
      )

      expect(ir.local_integratable_type).to eq('CUSTOM_TYPE')
    end
  end

  describe '#destroy_sharepoint' do
    it 'calls Sharepoint::Connector delete_datasource when app is sharepoint' do
      ir = described_class.new(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'SP-1',
        local_integratable_id: 70,
        local_integratable_type: 'Helpdesk::Ticket',
        account_id: @account.id
      )
      ir.save!

      connector = double('Sharepoint::Connector')
      allow(ir).to receive(:application_name).and_return('sharepoint')
      allow(Sharepoint::Connector).to receive(:new).with(resource: ir).and_return(connector)
      expect(connector).to receive(:delete_datasource)

      ir.send(:destroy_sharepoint)
    end

    it 'returns early when app is not sharepoint' do
      ir = described_class.create!(
        installed_application_id: test_installed_app.id,
        remote_integratable_id: 'SP-2',
        local_integratable_id: 71,
        local_integratable_type: 'Helpdesk::Ticket',
        account_id: @account.id
      )

      expect(Sharepoint::Connector).not_to receive(:new)

      ir.send(:destroy_sharepoint)
    end
  end

  describe '.find_installed_application' do
    it 'returns installed application for the account and application_id' do
      test_installed_app # ensure installed app exists in DB before lookup
      result = described_class.find_installed_application(@account, test_application.id)

      expect(result).to eq(test_installed_app)
    end

    it 'returns nil when account is blank' do
      expect(described_class.find_installed_application(nil, test_application.id)).to be_nil
    end

    it 'returns nil when application_id is blank' do
      expect(described_class.find_installed_application(@account, nil)).to be_nil
    end

    it 'returns nil when no matching installed application exists' do
      expect(described_class.find_installed_application(@account, 999_999)).to be_nil
    end
  end

  describe '#deregister_msteams' do
    before(:each) do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    end

    let(:application) { Integrations::Application.find_by(name: 'msteams') }
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let!(:installed_app) do
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
    end
    let!(:integrated_resource) do
      create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, tenant_id: tenant_id, channel_id: 1234, version: 'V7' } } })
    end

    context 'when integrated_resource is destroyed for MSTEAMS' do
      it 'enqueues RegistrationWorker and removes the MsteamsRemoteId mapping' do
        Integrations::MsteamsRemoteId.create!(account_id: installed_application.account_id, remote_id: tenant_id)
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::RegistrationWorker, { action: :uninstall, configs: integrated_resource.config_data })
        integrated_resource.send(:deregister_msteams)
        expect(Integrations::MsteamsRemoteId.find_by(remote_id: tenant_id)).to be_nil
      end
    end

    context 'when MsteamsRemoteId mapping does not exist' do
      it 'enqueues RegistrationWorker and does not raise error' do
        expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::RegistrationWorker, { action: :uninstall, configs: integrated_resource.config_data })
        integrated_resource.send(:deregister_msteams)
      end
    end
  end

  describe '#slack_workspace_deregister' do
    context 'when integrated_resource is destroyed' do
      context 'when integratable_type is SLACK' do
        it 'enqueues slack_deregister worker' do
          stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
          stub_request(:delete, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
          integrated_resource = installed_application.integrated_resources.new(remote_integratable_id: 'ABCD1234', config_data: {channel_id: 1234}, local_integratable_type: 'SLACK')
          integrated_resource.save
          expect(SidekiqWorker).to receive(:enqueue).with(
            ServiceBot::ChannelDeregisterWorker,
            configs: integrated_resource.config_data,
            channel: :slack
          )
          integrated_resource = installed_application.integrated_resources.find_by(remote_integratable_id: 'ABCD1234')
          integrated_resource.destroy
        end
      end

      context 'when integratable_type is not SLACK' do
        it 'does not enqueue slack_deregister worker' do
          stub_request(:get, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
          stub_request(:delete, 'https://gapi-staging.freshcloud.io/product/7/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
          integrated_resource = installed_application.integrated_resources.new(remote_integratable_id: 'ABCD1234', config_data: {channel_id: 1234}, local_integratable_type: 'MS_TEAMS')
          integrated_resource.save
          expect(SidekiqWorker).not_to receive(:enqueue)
          integrated_resource = installed_application.integrated_resources.find_by(remote_integratable_id: 'ABCD1234')
          integrated_resource.destroy
        end
      end
    end
  end
end
