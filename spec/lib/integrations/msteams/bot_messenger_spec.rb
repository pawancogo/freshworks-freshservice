# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Integrations::Msteams::BotMessenger do
  include IntegrationsHelper

  def msteams_installed_app
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_return(true)
    application_id = Integrations::Application.find_by(name: 'msteams')&.id || 35
    @ms_config = { inputs: { app_name: 'msteams', 'tenant_id': '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094 } }.with_indifferent_access
    FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: @ms_config)
  end

  context 'when msteams is installed with V1 version' do
    it 'calls hodor bot install api' do
      @agent.make_current
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:generate_jwt_token).and_return('1034')
      stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
      Integrations::Msteams::BotMessenger.new.auth_key_to_bot(msteams_installed_app)
      assert_requested :post, 'http://54d77271.ngrok.io/fs/install', times: 1
    end
  end

  context 'when ms teams uninstalled with V1 version' do
    it 'calls hodor bot uninstall api' do
      allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(false)
      stub_request(:any, 'http://54d77271.ngrok.io/fs/uninstall').to_return(status: 200, body: '', headers: {})
      Integrations::Msteams::BotMessenger.new.remove_auth_key_from_bot(msteams_installed_app)
      assert_requested :post, 'http://54d77271.ngrok.io/fs/uninstall', times: 1
    end
  end

  describe '#push_auth_key_to_bot' do
    context 'when msteams_v2_flag_disabled_or_freshid_v1? returns true' do
      before do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(false)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:generate_jwt_token).and_return('1034')
        stub_request(:any, 'http://54d77271.ngrok.io/fs/install').to_return(status: 200, body: '', headers: {})
      end
      it 'calls auth_key_to_bot' do
        messenger = described_class.new
        installed_app = msteams_installed_app
        expect(messenger).to receive(:auth_key_to_bot) do |arg|
          expect(arg.application_id).to eq(installed_app.application_id)
          expect(arg.account_id).to eq(installed_app.account_id)
          expect(arg.configs).to eq(installed_app.configs)
        end
        messenger.push_auth_key_to_bot(installed_app)
      end
    end

    context 'when both ms_teams_v2? and freshid_org_v2_enabled? are true' do
      before do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      end
      it 'does not call auth_key_to_bot' do
        messenger = described_class.new
        expect(messenger).not_to receive(:auth_key_to_bot)
        messenger.push_auth_key_to_bot(msteams_installed_app)
      end
    end

    context 'when only ms_teams_v2? is false' do
      before do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(false)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      end
      it 'calls auth_key_to_bot' do
        messenger = described_class.new
        installed_app = msteams_installed_app
        expect(messenger).to receive(:auth_key_to_bot) do |arg|
          expect(arg.application_id).to eq(installed_app.application_id)
          expect(arg.account_id).to eq(installed_app.account_id)
          expect(arg.configs).to eq(installed_app.configs)
        end
        messenger.push_auth_key_to_bot(installed_app)
      end
    end

    context 'when only freshid_org_v2_enabled? is false' do
      before do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
      end
      it 'calls auth_key_to_bot' do
        messenger = described_class.new
        installed_app = msteams_installed_app
        expect(messenger).to receive(:auth_key_to_bot) do |arg|
          expect(arg.application_id).to eq(installed_app.application_id)
          expect(arg.account_id).to eq(installed_app.account_id)
          expect(arg.configs).to eq(installed_app.configs)
        end
        messenger.push_auth_key_to_bot(installed_app)
      end
    end
  end

  describe '#add_msteams' do
    let(:messenger) { described_class.new }
    let(:installed_app) { msteams_installed_app }
    context 'when tenant_id is already mapped' do
      before do
        @remote_mapping = Integrations::MsteamsRemoteId.new
        @remote_mapping.account_id = installed_app.account_id
        @remote_mapping.remote_id = installed_app.configs[:inputs]['tenant_id']
        allow(@remote_mapping).to receive(:save).and_return(true)
        allow(Integrations::MsteamsRemoteId).to receive(:find_by).and_return(@remote_mapping)
      end

      it 'raises error for already linked account' do
        expect { messenger.send(:add_msteams, installed_app) }.to raise_error('Microsoft Teams has already been linked with another freshservice account.')
      end

      it 'adds error to installed_app' do
        begin
          messenger.send(:add_msteams, installed_app)
        rescue
          expect(installed_app.errors[:base]).to include(I18n.t('integrations.msteams.message.account_already_linked'))
        end
      end
    end

    context 'when tenant_id is not mapped' do
      let(:new_mapping) { Integrations::MsteamsRemoteId.new }
      before do
        allow(Integrations::MsteamsRemoteId).to receive(:find_by).and_return(nil)
        allow(Integrations::MsteamsRemoteId).to receive(:new).and_return(new_mapping)
        allow(new_mapping).to receive(:save).and_return(true)
      end
      it 'creates new mapping' do
        expect(new_mapping).to receive(:save).and_return(true)
        messenger.send(:add_msteams, installed_app)
      end

      it 'sets correct attributes on new mapping' do
        messenger.send(:add_msteams, installed_app)
        expect(new_mapping.account_id).to eq(installed_app.account_id)
        expect(new_mapping.remote_id).to eq(installed_app.configs[:inputs]['tenant_id'])
      end
    end

    context 'when tenant_id is blank' do
      let(:blank_config) { { inputs: { app_name: 'msteams', 'tenant_id': nil, channel_id: 1094 } }.with_indifferent_access }
      let(:blank_tenant_app) do
        app = msteams_installed_app
        allow(app).to receive(:configs).and_return(blank_config)
        app
      end
      before do
        allow(messenger).to receive(:get_remote_mapping).and_return(nil)
      end
    end
  end

  describe '#remove_msteams' do
    let(:messenger) { described_class.new }
    let(:installed_app) { msteams_installed_app }
    context 'when remote mapping exists' do
      let(:remote_mapping) { Integrations::MsteamsRemoteId.new }
      before do
        allow(messenger).to receive(:get_remote_mapping).and_return(remote_mapping)
      end
      it 'destroys the remote mapping' do
        expect(remote_mapping).to receive(:destroy)
        messenger.send(:remove_msteams, installed_app)
      end
    end

    context 'when remote mapping does not exist' do
      before do
        allow(messenger).to receive(:get_remote_mapping).and_return(nil)
      end
      it 'does not attempt to destroy nil mapping' do
        expect_any_instance_of(Integrations::MsteamsRemoteId).not_to receive(:destroy)
        messenger.send(:remove_msteams, installed_app)
      end
    end
  end

  describe '#auth_key_to_bot' do
    let(:messenger) { described_class.new }
    context 'when tenant_id is blank' do
      let(:blank_config) { { inputs: { app_name: 'msteams', 'tenant_id': nil, channel_id: 1094 } }.with_indifferent_access }
      let(:blank_tenant_app) do
        app = msteams_installed_app
        allow(app).to receive(:configs).and_return(blank_config)
        app
      end

      it 'returns early without making HTTP request' do
        expect(HTTParty).not_to receive(:post)
        messenger.auth_key_to_bot(blank_tenant_app)
      end

      it 'returns nil' do
        expect(messenger.auth_key_to_bot(blank_tenant_app)).to be_nil
      end
    end

    context 'when tenant_id is empty string' do
      let(:empty_config) { { inputs: { app_name: 'msteams', 'tenant_id': '', channel_id: 1094 } }.with_indifferent_access }
      let(:empty_tenant_app) do
        app = msteams_installed_app
        allow(app).to receive(:configs).and_return(empty_config)
        app
      end

      it 'returns early without making HTTP request' do
        expect(HTTParty).not_to receive(:post)
        messenger.auth_key_to_bot(empty_tenant_app)
      end

      it 'returns nil' do
        expect(messenger.auth_key_to_bot(empty_tenant_app)).to be_nil
      end
    end
  end

  describe '#remove_auth_key_from_bot' do
    let(:messenger) { described_class.new }
    let(:installed_app) { msteams_installed_app }

    context 'when multi_msteams_tenant? is enabled' do
      it 'returns early without calling uninstall endpoint' do
        allow(WorkspaceStrategies::Helpers::ServiceBot).to receive(:fetch).with(:multi_msteams_tenant?).and_return(true)
        expect(HTTParty).not_to receive(:post)
        messenger.remove_auth_key_from_bot(installed_app)
      end
    end

    context 'when an error occurs' do
      before do
        allow(WorkspaceStrategies::Helpers::ServiceBot).to receive(:fetch).with(:multi_msteams_tenant?).and_return(false)
        allow(HTTParty).to receive(:post).and_raise(StandardError)
        allow(Rails.logger).to receive(:error)
      end

      it 'logs error message' do
        expect(Rails.logger).to receive(:error).with('Failed to push auth key to bot')
        messenger.remove_auth_key_from_bot(installed_app)
      end

      it 'does not raise error' do
        expect { messenger.remove_auth_key_from_bot(installed_app) }.not_to raise_error
      end

      it 'still attempts to remove msteams mapping' do
        expect(messenger).to receive(:remove_msteams).with(installed_app)
        messenger.remove_auth_key_from_bot(installed_app)
      end
    end
  end
end
