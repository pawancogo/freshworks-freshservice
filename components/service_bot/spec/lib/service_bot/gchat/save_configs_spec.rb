# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::SaveConfigs, type: :unit do
  before do
    @agent.make_current
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
  end

  let(:account) { Account.current }
  let(:params) { { 'channel_id' => 'ch_123' } }
  let(:subject_instance) { described_class.new(params: params) }

  let(:gchat_application) do
    Integrations::Application.find_by(name: 'service_bot_gchat') ||
      FactoryBot.create(:application,
                        name: 'service_bot_gchat',
                        display_name: 'GChat',
                        listing_order: 97,
                        application_type: 'gchat',
                        options: {})
  end

  let(:installed_app) do
    account.installed_applications.create!(
      application: gchat_application,
      configs: { 'notifications' => { 'ticket_reply' => true }, 'version' => 'V1', 'channel_id' => 'old_ch' }
    )
  end

  describe 'DEFAULT_INPUTS' do
    it 'contains expected notification keys' do
      expected = {
        'notifications' => {
          'ticket_reply' => true,
          'ticket_status_change' => true,
          'sr_approval' => true,
          'change_approval' => true
        }
      }
      expect(described_class::DEFAULT_INPUTS).to eq(expected)
    end

    it 'is frozen' do
      expect(described_class::DEFAULT_INPUTS).to be_frozen
    end
  end

  describe '#initialize' do
    it 'stores account and channel_id from params' do
      instance = described_class.new(params: params)
      expect(instance.instance_variable_get(:@account)).to eq(account)
      expect(instance.instance_variable_get(:@channel_id)).to eq('ch_123')
    end
  end

  describe '#call' do
    before do
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return(states)
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:expire!)
    end

    context 'when app_upgrade? is true' do
      let(:states) { { upgrade_available: true }.with_indifferent_access }

      it 'updates version and returns without calling set_configs' do
        installed_app
        allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)
        allow(installed_app).to receive(:save!).and_return(true)
        expect_any_instance_of(described_class).not_to receive(:set_configs)
        subject_instance.call
        expect(installed_app.configs['version']).to eq(ServiceBot.gchat_install_version)
      end
    end

    context 'when app_upgrade? is false and states present (not direct_call_or_upgrade)' do
      let(:states) { { virtual_agent: false, upgrade_available: nil }.with_indifferent_access }

      it 'sets configs, saves, enables gen_ai flags check, and expires keys' do
        installed_app
        allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)
        allow(installed_app).to receive(:save).and_return(true)

        subject_instance.call

        expect(installed_app.configs['channel_id']).to eq('ch_123')
        expect(installed_app.configs['version']).to eq(ServiceBot.gchat_install_version)
        expect(installed_app.configs['notifications']['ticket_reply']).to be true
        expect(installed_app.configs['notifications']['ticket_status_change']).to be true
        expect(ServiceBot::Gchat::InstallationConfigs).to have_received(:expire!)
      end
    end

    context 'when direct_call_or_upgrade? is true (states blank)' do
      let(:states) { {}.with_indifferent_access }

      it 'sets configs and saves but does not expire keys or enable gen_ai flags' do
        installed_app
        allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)

        expect(ServiceBot::GenAiConfigs).not_to receive(:enable_flags)
        expect(ServiceBot::Gchat::InstallationConfigs).not_to receive(:expire!)

        subject_instance.call
      end
    end

    context 'when StandardError is raised' do
      let(:states) { {}.with_indifferent_access }

      it 'logs the error and re-raises' do
        allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_raise(StandardError, 'db error')

        expect(Rails.logger).to receive(:error).with(/GChat SaveConfigs failed.*db error/)
        expect { subject_instance.call }.to raise_error(StandardError, 'db error')
      end

      it 'handles error with nil backtrace' do
        error = StandardError.new('nil trace')
        allow(error).to receive(:backtrace).and_return(nil)
        allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:save).and_raise(error)

        expect(Rails.logger).to receive(:error).with(/GChat SaveConfigs failed.*nil trace/)
        expect { subject_instance.call }.to raise_error(StandardError, 'nil trace')
      end
    end
  end

  describe '#direct_call_or_upgrade?' do
    it 'returns true when states are blank' do
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({}.with_indifferent_access)
      expect(subject_instance.direct_call_or_upgrade?).to be true
    end

    it 'returns false when states are present' do
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({ virtual_agent: true }.with_indifferent_access)
      expect(subject_instance.direct_call_or_upgrade?).to be false
    end

    it 'is memoized after first call' do
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({ virtual_agent: true }.with_indifferent_access)
      first = subject_instance.direct_call_or_upgrade?
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({}.with_indifferent_access)
      second = subject_instance.direct_call_or_upgrade?
      expect(first).to eq(second)
    end
  end

  describe '#update_version (private)' do
    it 'updates configs version and saves the application' do
      installed_app
      allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)
      allow(installed_app).to receive(:save!).and_return(true)
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({ upgrade_available: true }.with_indifferent_access)

      subject_instance.call

      expect(installed_app.configs['version']).to eq(ServiceBot.gchat_install_version)
    end
  end

  describe '#set_configs (private)' do
    it 'deep merges DEFAULT_INPUTS, existing configs, and updated_configs' do
      installed_app
      allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({ virtual_agent: true }.with_indifferent_access)

      subject_instance.send(:set_configs)

      configs = installed_app.configs
      expect(configs['notifications']['ticket_reply']).to be true
      expect(configs['notifications']['ticket_status_change']).to be true
      expect(configs['notifications']['sr_approval']).to be true
      expect(configs['notifications']['change_approval']).to be true
      expect(configs['virtual_agent']).to be true
      expect(configs['version']).to eq(ServiceBot.gchat_install_version)
      expect(configs['channel_id']).to eq('ch_123')
    end
  end

  describe '#updated_configs (private)' do
    it 'includes virtual_agent, version, and channel_id' do
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({ virtual_agent: true }.with_indifferent_access)
      result = subject_instance.send(:updated_configs)
      expect(result).to eq({
        'virtual_agent' => true,
        'version' => ServiceBot.gchat_install_version,
        'channel_id' => 'ch_123'
      })
    end

    it 'compacts nil values' do
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({}.with_indifferent_access)
      result = subject_instance.send(:updated_configs)
      expect(result).not_to have_key('virtual_agent')
      expect(result['version']).to eq(ServiceBot.gchat_install_version)
      expect(result['channel_id']).to eq('ch_123')
    end
  end

  describe '#enable_gen_ai_flags (private)' do
    before do
      installed_app
      allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)
    end

    context 'when virtual_agent is true in states' do
      before do
        allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({ virtual_agent: true }.with_indifferent_access)
        allow(ServiceBot::GenAiConfigs).to receive(:enable_flags)
        allow(ServiceBot::GenAiConfigs).to receive(:update_freddy_configs)
        allow_any_instance_of(ServiceBot::DefaultVaTestingConfig).to receive(:call).and_return(installed_app.configs)
        allow(installed_app).to receive(:save!)
        allow_any_instance_of(ServiceBot::Services::TestingConfigService).to receive(:set_activation_reminder)
        allow(account).to receive(:clear_mee_va_legacy_cx!)
      end

      it 'enables gen ai flags' do
        subject_instance.send(:enable_gen_ai_flags)
        expect(ServiceBot::GenAiConfigs).to have_received(:enable_flags)
      end

      it 'updates freddy configs with va_summarized true' do
        subject_instance.send(:enable_gen_ai_flags)
        expect(ServiceBot::GenAiConfigs).to have_received(:update_freddy_configs).with(va_summarized: true)
      end

      it 'sets va testing config and activation reminder' do
        expect_any_instance_of(ServiceBot::Services::TestingConfigService).to receive(:set_activation_reminder)
        subject_instance.send(:enable_gen_ai_flags)
      end

      it 'clears legacy cx flag' do
        subject_instance.send(:enable_gen_ai_flags)
        expect(account).to have_received(:clear_mee_va_legacy_cx!)
      end
    end

    context 'when virtual_agent is false in states' do
      before do
        allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({ virtual_agent: false }.with_indifferent_access)
      end

      it 'does not enable gen ai flags' do
        expect(ServiceBot::GenAiConfigs).not_to receive(:enable_flags)
        subject_instance.send(:enable_gen_ai_flags)
      end
    end
  end

  describe '#installed_application (private)' do
    context 'when app is already installed' do
      it 'returns the existing installed application' do
        installed_app
        allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)
        result = subject_instance.send(:installed_application)
        expect(result).to eq(installed_app)
      end
    end

    context 'when app is not installed' do
      it 'builds a new installed application with DEFAULT_INPUTS' do
        allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
        result = subject_instance.send(:installed_application)
        expect(result).to be_a(Integrations::InstalledApplication)
        expect(result.new_record?).to be true
        expect(result.configs).to eq(described_class::DEFAULT_INPUTS)
      end
    end

    it 'is memoized' do
      installed_app
      allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)
      first = subject_instance.send(:installed_application)
      second = subject_instance.send(:installed_application)
      expect(first).to equal(second)
    end
  end

  describe '#app_upgrade? (private)' do
    it 'returns true when states has upgrade_available' do
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({ upgrade_available: true }.with_indifferent_access)
      expect(subject_instance.send(:app_upgrade?)).to be true
    end

    it 'returns nil when states does not have upgrade_available' do
      allow(ServiceBot::Gchat::InstallationConfigs).to receive(:states).and_return({}.with_indifferent_access)
      expect(subject_instance.send(:app_upgrade?)).to be_nil
    end
  end

  describe '#expire_keys (private)' do
    it 'calls InstallationConfigs.expire!' do
      expect(ServiceBot::Gchat::InstallationConfigs).to receive(:expire!)
      subject_instance.send(:expire_keys)
    end
  end

  describe '#initialize logging' do
    it 'logs the channel_id from params' do
      expect(Rails.logger).to receive(:info).with(/GChat SaveConfigs: channel_id=/)

      described_class.new(params: params)
    end
  end

  describe '#installed_app (private)' do
    it 'delegates to Account#installed_app_data for service_bot_gchat' do
      installed_app
      expect(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)

      subject_instance.send(:installed_app)
    end
  end

  describe '#application (private)' do
    it 'memoizes the Integrations::Application lookup' do
      allow(Integrations::Application).to receive(:find_by).with(name: :service_bot_gchat).and_return(gchat_application)

      subject_instance.send(:application)
      subject_instance.send(:application)

      expect(Integrations::Application).to have_received(:find_by).with(name: :service_bot_gchat).once
    end
  end

  describe '#testing_config_service (private)' do
    it 'builds TestingConfigService with gchat channel_type' do
      expect(ServiceBot::Services::TestingConfigService).to receive(:new).with(params: { channel_type: 'gchat' }).and_call_original

      subject_instance.send(:testing_config_service)
    end
  end

  describe '#set_va_testing_config (private)' do
    it 'merges default VA testing config, saves, and sets activation reminder' do
      installed_app
      allow(account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app)
      merged = installed_app.configs.merge('va_testing' => true)
      allow_any_instance_of(ServiceBot::DefaultVaTestingConfig).to receive(:call).and_return(merged)
      allow(installed_app).to receive(:save!).and_return(true)
      reminder = instance_double(ServiceBot::Services::TestingConfigService, set_activation_reminder: true)
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(reminder)

      subject_instance.send(:set_va_testing_config)

      expect(installed_app.configs).to eq(merged)
      expect(reminder).to have_received(:set_activation_reminder)
    end
  end
end
