# frozen_string_literal: true

require "spec_helper"

RSpec.describe IntegrationServices::Services::ServiceBot::MsteamsInstallationHandler do

  describe "#call" do
    before do
      @agent.make_current
      @msteams_installation_handler = IntegrationServices::Services::ServiceBot::MsteamsInstallationHandler.new(installed_application: install_msteams)
    end

    it 'should return true on successful installation for v4' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
      allow_any_instance_of(ServiceBot::MsteamsAppRegistration).to receive(:call).and_return(true)
      allow_any_instance_of(ServiceBot::MsteamsAppRegistration).to receive(:error_messages).and_return(nil)
      expect(@msteams_installation_handler.call).to be(true)
    end

    it "should return false on failed installation" do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
      allow_any_instance_of(ServiceBot::MsteamsAppRegistration).to receive(:call).and_return(false)
      allow_any_instance_of(ServiceBot::MsteamsAppRegistration).to receive(:error_messages).and_return("error")
      expect(@msteams_installation_handler.call).to be(false)
      expect(@msteams_installation_handler.error_message).to be("error")
    end

    it 'should return true on successful installation for stable version' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(ServiceBot::MsteamsAppRegistration).to receive(:call).and_return(true)
      allow_any_instance_of(ServiceBot::MsteamsAppRegistration).to receive(:error_messages).and_return(nil)
      expect(@msteams_installation_handler.call).to be(true)
      expect(@installed_application.configs[:inputs]['version']).to eq('V6')
    end
  end

  describe '#msteams_registration (private)' do
    before do
      @agent.make_current
      @msteams_installation_handler = described_class.new(installed_application: install_msteams)
    end

    it 'creates a MsteamsAppRegistration with the installed_application' do
      expect(ServiceBot::MsteamsAppRegistration).to receive(:new).with(
        installed_app: @installed_application
      ).and_call_original

      @msteams_installation_handler.send(:msteams_registration)
    end

    it 'is memoized across multiple calls' do
      first = @msteams_installation_handler.send(:msteams_registration)
      second = @msteams_installation_handler.send(:msteams_registration)
      expect(first).to equal(second)
    end
  end

  describe '#inject_version (private)' do
    before do
      @agent.make_current
      @msteams_installation_handler = described_class.new(installed_application: install_msteams)
    end

    context 'when msteams_v2_enabled? is true' do
      before do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
      end

      it 'sets version to ServiceBot.ms_teams_install_version' do
        @msteams_installation_handler.send(:inject_version)
        expect(@installed_application.configs[:inputs]['version']).to eq(::ServiceBot.ms_teams_install_version)
      end
    end

    context 'when msteams_v2_enabled? is false' do
      before do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(false)
      end

      it 'does not modify the version' do
        original_version = @installed_application.configs[:inputs]['version']
        @msteams_installation_handler.send(:inject_version)
        expect(@installed_application.configs[:inputs]['version']).to eq(original_version)
      end
    end
  end

  describe '#update_configs (private)' do
    before do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
      @msteams_installation_handler = described_class.new(installed_application: install_msteams)
    end

    it 'sets ml_suggestions to true' do
      allow(@installed_application).to receive(:save).and_return(true)
      @msteams_installation_handler.send(:update_configs)
      expect(@installed_application.configs[:inputs]['ml_suggestions']).to be true
    end

    it 'saves the installed_application' do
      expect(@installed_application).to receive(:save)
      @msteams_installation_handler.send(:update_configs)
    end
  end

  describe '#msteams_v2_enabled? (private)' do
    before do
      @agent.make_current
      @msteams_installation_handler = described_class.new(installed_application: install_msteams)
    end

    it 'returns true when both freshid_org_v2_enabled? and ms_teams_v2? are true' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
      expect(@msteams_installation_handler.send(:msteams_v2_enabled?)).to be true
    end

    it 'returns false when freshid_org_v2_enabled? is false' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
      expect(@msteams_installation_handler.send(:msteams_v2_enabled?)).to be false
    end

    it 'returns false when ms_teams_v2? is false' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(false)
      expect(@msteams_installation_handler.send(:msteams_v2_enabled?)).to be false
    end
  end

  describe '#error_message' do
    before do
      @agent.make_current
      @msteams_installation_handler = described_class.new(installed_application: install_msteams)
    end

    it 'delegates to msteams_registration.error_messages' do
      allow_any_instance_of(ServiceBot::MsteamsAppRegistration).to receive(:error_messages).and_return('some error')
      expect(@msteams_installation_handler.error_message).to eq('some error')
    end
  end

  def install_msteams
    allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    application_id = Integrations::Application.find_by(name: 'msteams')&.id || 35
    @ms_config = {inputs: {app_name: 'msteams', tenant_id: '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094}}
    @installed_application = FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: @ms_config)
    @installed_application.save
    @installed_application
  end
end
