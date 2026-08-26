# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::GchatController, type: :controller do
  include IntegrationsHelper
  routes { ServiceBot::Engine.routes }
  before { setup }

  before do
    allow(@controller).to receive(:check_privilege).and_return(true)
  end

  before_all do
    @account.reload
    @account.make_current
  end

  def ensure_gchat_integration_application!
    return if Integrations::Application.exists?(name: 'service_bot_gchat')

    Integrations::Application.create!(
      name: 'service_bot_gchat',
      display_name: 'integrations.servicebot.gchat.label',
      description: 'integrations.servicebot.gchat.description',
      account_id: Integrations::Constants::SYSTEM_ACCOUNT_ID,
      listing_order: 54,
      options: {
        direct_install: true,
        auth_url: '/integrations/service_bot/gchat/oauth',
        edit_url: '/a/admin/gchat/settings'
      },
      application_type: 'gchat'
    )
  end

  def install_gchat_app
    ensure_gchat_integration_application!
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(true)
    @account.installed_applications.with_name('service_bot_gchat').destroy_all
    input_options = {
      'notifications' => {
        'ticket_status_change' => true,
        'ticket_reply' => true,
        'sr_approval' => true,
        'change_approval' => true
      },
      'virtual_agent' => true,
      'version' => ServiceBot.gchat_install_version.to_s,
      'channel_id' => 12_345
    }
    create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'service_bot_gchat' })
  end

  let(:base_configs) { { 'virtual_agent' => false, 'notifications' => {} }.with_indifferent_access }
  let(:installed_app_double) do
    instance_double(Integrations::InstalledApplication, configs: base_configs, save!: true)
  end
  let(:validator_ok) do
    instance_double(
      ServiceBot::Validators::GchatValidation,
      valid?: true,
      errors: double(blank?: true, full_messages: []),
      error_options: nil
    )
  end
  let(:validator_bad) do
    validation_model = Class.new { include ActiveModel::Model }.new
    validation_errors = ActiveModel::Errors.new(validation_model)
    validation_errors.add(:virtual_agent, :invalid)
    instance_double(
      ServiceBot::Validators::GchatValidation,
      valid?: false,
      errors: validation_errors,
      error_options: nil
    )
  end

  describe 'ALLOWED_CONFIG_PARAMS' do
    it 'is frozen' do
      expect(described_class::ALLOWED_CONFIG_PARAMS).to be_frozen
    end

    it 'includes expected scalar keys' do
      flat_keys = described_class::ALLOWED_CONFIG_PARAMS.select { |p| p.is_a?(Symbol) }
      expect(flat_keys).to include(:virtual_agent, :testing_mode, :mandate_business_rules, :auto_incident_creation)
    end

    it 'includes notifications and testing_group nested params' do
      hash_keys = described_class::ALLOWED_CONFIG_PARAMS.select { |p| p.is_a?(Hash) }
      expect(hash_keys.flat_map(&:keys)).to include(:notifications, :testing_group)
    end
  end

  describe '#show' do
    before do
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app_double)
      allow(ServiceBot::Gchat::AppConfigs).to receive(:new).and_return(double(call: { installed: true, configs: {} }))
    end

    it 'returns ok and renders gchat_json' do
      get :show, format: :json
      expect(response).to have_http_status(:ok)
    end
  end

  describe '#destroy' do
    before do
      allow(BaseRedis).to receive(:set_key_and_expiry)
    end

    it 'returns no content when gchat is installed' do
      install_gchat_app
      delete :destroy
      expect(response).to have_http_status(:no_content)
    end

    it 'sets the channel delete key in Redis' do
      install_gchat_app
      expected_key = Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :service_bot_gchat, account_id: @account.id }
      expect(BaseRedis).to receive(:set_key_and_expiry).with(expected_key, anything, 300)
      delete :destroy
    end

    it 'returns no content when gchat is not installed' do
      delete :destroy
      expect(response).to have_http_status(:no_content)
    end
  end

  describe '#update' do
    before do
      allow(ServiceBot::Validators::GchatValidation).to receive(:new).and_return(validator_ok)
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:service_bot_gchat).and_return(installed_app_double)
      allow(installed_app_double).to receive(:configs=)
      allow(ServiceBot::GenAiConfigs).to receive(:enable_flags)
      allow(ServiceBot::GenAiConfigs).to receive(:update_freddy_configs)
      allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
    end

    it 'returns success when validation succeeds' do
      allow(ServiceBot::Gchat::AppConfigs).to receive(:new).and_return(double(call: { installed: true }))
      patch :update, params: { configs: { virtual_agent: true } }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'permits notifications under configs and returns success' do
      allow(ServiceBot::Gchat::AppConfigs).to receive(:new).and_return(double(call: { installed: true }))
      patch :update, params: {
        configs: {
          mandate_business_rules: false,
          notifications: {
            ticket_reply: true,
            ticket_status_change: true,
            sr_approval: true,
            change_approval: true
          }
        }
      }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'does not update when validation fails' do
      allow(ServiceBot::Validators::GchatValidation).to receive(:new).and_return(validator_bad)
      patch :update, params: { configs: { virtual_agent: true } }, format: :json
      expect(response).not_to have_http_status(:ok)
    end

    it 'returns unprocessable_entity when update_app_settings raises StandardError' do
      allow(installed_app_double).to receive(:save!).and_raise(StandardError, 'save failed')
      allow(ServiceBot::Gchat::AppConfigs).to receive(:new).and_return(double(call: { installed: true }))
      patch :update, params: { configs: { virtual_agent: true } }, format: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end

    context 'with testing_mode in params' do
      it 'invokes VaTestingConfig when testing_mode is present' do
        allow(ServiceBot::Gchat::AppConfigs).to receive(:new).and_return(double(call: { installed: true }))
        va_config = double('VaTestingConfig', call: base_configs)
        expect(ServiceBot::VaTestingConfig).to receive(:new).with(:gchat, anything, anything).and_return(va_config)

        patch :update, params: { configs: { testing_mode: true } }, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with testing_group in params' do
      it 'invokes VaTestingConfig when testing_group is present' do
        allow(ServiceBot::Gchat::AppConfigs).to receive(:new).and_return(double(call: { installed: true }))
        va_config = double('VaTestingConfig', call: base_configs)
        expect(ServiceBot::VaTestingConfig).to receive(:new).with(:gchat, anything, anything).and_return(va_config)

        patch :update, params: { configs: { testing_group: { channel_name: 'test', users: [1] } } }, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with empty configs' do
      it 'treats blank configs as empty hash' do
        allow(ServiceBot::Gchat::AppConfigs).to receive(:new).and_return(double(call: { installed: true }))
        patch :update, params: { configs: {} }, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'gen_ai_configs' do
      before do
        allow(ServiceBot::Gchat::AppConfigs).to receive(:new).and_return(double(call: { installed: true }))
      end

      it 'skips gen_ai_configs update for legacy VA account with virtual_agent present' do
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(true)
        expect(ServiceBot::GenAiConfigs).not_to receive(:enable_flags)
        patch :update, params: { configs: { virtual_agent: true } }, format: :json
      end

      it 'enables gen_ai flags for non-legacy account with virtual_agent enabled' do
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(false)
        expect(ServiceBot::GenAiConfigs).to receive(:enable_flags)
        expect(ServiceBot::GenAiConfigs).to receive(:update_freddy_configs)
        patch :update, params: { configs: { virtual_agent: true } }, format: :json
      end

      it 'enables gen_ai flags when opt_for_advance_va is present' do
        allow_any_instance_of(Account).to receive(:mee_va_legacy_cx?).and_return(false)
        expect(ServiceBot::GenAiConfigs).to receive(:enable_flags)
        expect(ServiceBot::GenAiConfigs).to receive(:update_freddy_configs).with(va_summarized: 'true')
        patch :update, params: { configs: { virtual_agent: false }, opt_for_advance_va: 'true' }, format: :json
      end
    end
  end

  describe 'private methods' do
    let(:ctrl) { described_class.new }

    before do
      allow(ctrl).to receive(:current_account).and_return(@account)
      allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new({}))
    end

    describe '#legacy_va_account?' do
      it 'delegates to Account.current.mee_va_legacy_cx?' do
        allow(Account.current).to receive(:mee_va_legacy_cx?).and_return(true)
        expect(ctrl.send(:legacy_va_account?)).to be true
      end

      it 'returns false when account is not legacy' do
        allow(Account.current).to receive(:mee_va_legacy_cx?).and_return(false)
        expect(ctrl.send(:legacy_va_account?)).to be false
      end
    end

    describe '#testing_config_in_params?' do
      it 'returns true when testing_mode is in params' do
        allow(ctrl).to receive(:permitted_config_params).and_return({ testing_mode: true }.with_indifferent_access)
        expect(ctrl.send(:testing_config_in_params?)).to be true
      end

      it 'returns true when testing_group is in params' do
        allow(ctrl).to receive(:permitted_config_params).and_return({ testing_group: { users: [1] } }.with_indifferent_access)
        expect(ctrl.send(:testing_config_in_params?)).to be true
      end

      it 'returns false when neither is present' do
        allow(ctrl).to receive(:permitted_config_params).and_return({ virtual_agent: true }.with_indifferent_access)
        expect(ctrl.send(:testing_config_in_params?)).to be false
      end
    end

    describe '#va_summarized' do
      before do
        allow(ctrl).to receive(:permitted_config_params).and_return({}.with_indifferent_access)
      end

      it 'returns opt_for_advance_va param value when key is present' do
        allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new(opt_for_advance_va: 'yes'))
        expect(ctrl.send(:va_summarized)).to eq('yes')
      end

      it 'returns virtual_agent config value for non-legacy accounts' do
        allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new({}))
        allow(ctrl).to receive(:permitted_config_params).and_return({ virtual_agent: true }.with_indifferent_access)
        allow(Account.current).to receive(:mee_va_legacy_cx?).and_return(false)
        expect(ctrl.send(:va_summarized)).to be true
      end

      it 'returns false for legacy accounts without opt_for_advance_va' do
        allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new({}))
        allow(Account.current).to receive(:mee_va_legacy_cx?).and_return(true)
        expect(ctrl.send(:va_summarized)).to be false
      end
    end

    describe '#app_configs' do
      it 'returns a ServiceBot::Gchat::AppConfigs instance' do
        result = ctrl.send(:app_configs)
        expect(result).to be_a(ServiceBot::Gchat::AppConfigs)
      end

      it 'memoizes the result' do
        first = ctrl.send(:app_configs)
        second = ctrl.send(:app_configs)
        expect(first).to equal(second)
      end
    end

    describe '#installed_app' do
      it 'fetches installed_app_data for service_bot_gchat' do
        expect(@account).to receive(:installed_app_data).with(:service_bot_gchat)
        ctrl.send(:installed_app)
      end
    end

    describe '#current_space' do
      it 'returns the installed_app' do
        app_double = double('InstalledApp')
        allow(ctrl).to receive(:installed_app).and_return(app_double)
        expect(ctrl.send(:current_space)).to eq(app_double)
      end

      it 'memoizes the result' do
        app_double = double('InstalledApp')
        allow(ctrl).to receive(:installed_app).and_return(app_double)
        ctrl.send(:current_space)
        ctrl.send(:current_space)
        expect(ctrl).to have_received(:installed_app).once
      end
    end

    describe '#validator' do
      it 'returns a GchatValidation instance' do
        allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new({ configs: {} }))
        result = ctrl.send(:validator)
        expect(result).to be_a(ServiceBot::Validators::GchatValidation)
      end

      it 'memoizes the result' do
        allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new({ configs: {} }))
        first = ctrl.send(:validator)
        second = ctrl.send(:validator)
        expect(first).to equal(second)
      end
    end

    describe '#set_channel_delete_key' do
      it 'sets redis key with 300s expiry' do
        expected_key = Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :service_bot_gchat, account_id: @account.id }
        expect(BaseRedis).to receive(:set_key_and_expiry).with(expected_key, anything, 300)
        ctrl.send(:set_channel_delete_key)
      end
    end

    describe '#permitted_config_params' do
      it 'returns empty hash when configs param is blank' do
        allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new({}))
        expect(ctrl.send(:permitted_config_params)).to eq({})
      end

      it 'returns indifferent access hash when configs present' do
        allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new(configs: { virtual_agent: true }))
        result = ctrl.send(:permitted_config_params)
        expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
        expect(result[:virtual_agent]).to be true
      end

      it 'strips nil values with compact after permit' do
        allow(ctrl).to receive(:params).and_return(
          ActionController::Parameters.new(configs: { virtual_agent: nil, mandate_business_rules: true })
        )
        result = ctrl.send(:permitted_config_params)
        expect(result[:mandate_business_rules]).to be true
        expect(result).not_to have_key(:virtual_agent)
      end
    end
  end

  describe '#gchat_json' do
    let(:ctrl) { described_class.new }

    before do
      allow(ctrl).to receive(:current_account).and_return(@account)
    end

    it 'returns app_configs#call payload' do
      payload = { installed: true, configs: {} }
      app_configs = instance_double(ServiceBot::Gchat::AppConfigs, call: payload)
      allow(ctrl).to receive(:app_configs).and_return(app_configs)
      expect(ctrl.send(:gchat_json)).to eq(payload)
    end
  end

  describe '#update_app_settings' do
    let(:ctrl) { described_class.new }

    before do
      allow(ctrl).to receive(:current_account).and_return(@account)
    end

    it 'deep-merges permitted configs and saves the space' do
      space = instance_double(Integrations::InstalledApplication, save!: true)
      allow(space).to receive(:configs).and_return({}.with_indifferent_access)
      allow(ctrl).to receive(:current_space).and_return(space)
      allow(ctrl).to receive(:permitted_config_params).and_return({ virtual_agent: true }.with_indifferent_access)
      allow(ctrl).to receive(:update_test_mode_configs)
      expect(space).to receive(:configs=) do |merged|
        expect(merged[:virtual_agent]).to be true
      end
      expect(space).to receive(:save!)
      ctrl.send(:update_app_settings)
    end
  end

  describe '#update_gen_ai_configs' do
    let(:ctrl) { described_class.new }

    before do
      allow(ctrl).to receive(:current_account).and_return(@account)
      allow(ServiceBot::GenAiConfigs).to receive(:update_freddy_configs)
    end

    it 'updates freddy configs without enable_flags when virtual_agent is false on a non-legacy account' do
      allow(ctrl).to receive(:params).and_return(ActionController::Parameters.new({}))
      allow(ctrl).to receive(:permitted_config_params).and_return({ virtual_agent: false }.with_indifferent_access)
      allow(Account.current).to receive(:mee_va_legacy_cx?).and_return(false)
      expect(ServiceBot::GenAiConfigs).not_to receive(:enable_flags)
      expect(ServiceBot::GenAiConfigs).to receive(:update_freddy_configs).with(va_summarized: false)
      ctrl.send(:update_gen_ai_configs)
    end
  end
end
