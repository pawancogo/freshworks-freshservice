# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::ServiceBot::Gchat, type: :unit do
  let(:params) { { channel_id: 7839866231326600794, name: 'My Gchat Space' } }
  let(:service) { described_class.new(params: params) }

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
    unless Integrations::Application.exists?(name: 'service_bot_gchat')
      Integrations::Application.create!(
        name: 'service_bot_gchat',
        display_name: 'integrations.servicebot.gchat.label',
        description: 'integrations.servicebot.gchat.description',
        account_id: Integrations::Constants::SYSTEM_ACCOUNT_ID,
        listing_order: 54,
        options: { direct_install: true },
        application_type: 'gchat'
      )
    end
  end

  describe '#initialize' do
    it 'stores params with indifferent access' do
      inst = described_class.new(params: { 'channel_id' => 123 })
      expect(inst.instance_variable_get(:@params)[:channel_id]).to eq(123)
    end

    it 'defaults nil params to empty hash' do
      inst = described_class.new(params: nil)
      expect(inst.instance_variable_get(:@params)).to eq({}.with_indifferent_access)
    end

    it 'sets @current_account to Account.current' do
      expect(service.instance_variable_get(:@current_account)).to eq(Account.current)
    end
  end

  describe '#install' do
    it 'builds and saves an installed application' do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_return(true)
      expect(service.install).to be true
    end

    it 'builds installed_application with correct configs' do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_return(true)
      service.install

      installed_app = service.send(:installed_application)
      configs = installed_app.configs

      expect(configs['channel_id']).to eq(7839866231326600794)
      expect(configs['version']).to eq(::ServiceBot.gchat_install_version)
      expect(configs['virtual_agent']).to be true
      expect(configs['space_name']).to eq('My Gchat Space')
      expect(configs['notifications']).to eq({
        'ticket_status_change' => true,
        'ticket_reply' => true,
        'sr_approval' => true,
        'change_approval' => true
      })
    end

    it 'associates with the service_bot_gchat application' do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_return(true)
      service.install

      installed_app = service.send(:installed_application)
      expect(installed_app.application.name).to eq('service_bot_gchat')
    end
  end

  describe '#errors' do
    it 'delegates errors to installed_application' do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_return(false)
      service.install
      expect(service.errors).to be_a(ActiveModel::Errors)
    end
  end

  describe '#send(:default_configs)' do
    it 'returns a hash with all required keys' do
      result = service.send(:default_configs)
      expect(result.keys).to contain_exactly('channel_id', 'version', 'notifications', 'virtual_agent', 'space_name')
    end

    it 'sets virtual_agent to true' do
      expect(service.send(:default_configs)['virtual_agent']).to be true
    end

    it 'sets version from ServiceBot.gchat_install_version' do
      expect(service.send(:default_configs)['version']).to eq(::ServiceBot.gchat_install_version)
    end
  end

  describe '#send(:notification_configs)' do
    it 'returns the expected notification settings' do
      result = service.send(:notification_configs)
      expect(result).to eq({
        'ticket_status_change' => true,
        'ticket_reply' => true,
        'sr_approval' => true,
        'change_approval' => true
      })
    end
  end

  describe '#send(:application)' do
    it 'finds the service_bot_gchat application' do
      app = service.send(:application)
      expect(app).to be_a(Integrations::Application)
      expect(app.name).to eq('service_bot_gchat')
    end
  end

  describe '#send(:installed_application)' do
    it 'builds an InstalledApplication on the current account' do
      installed_app = service.send(:installed_application)
      expect(installed_app).to be_a(Integrations::InstalledApplication)
      expect(installed_app.account_id).to eq(Account.current.id)
    end

    it 'memoizes the result' do
      first = service.send(:installed_application)
      second = service.send(:installed_application)
      expect(first).to equal(second)
    end
  end
end
