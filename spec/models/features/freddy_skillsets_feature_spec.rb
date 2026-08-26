# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FreddySkillsetsFeature, type: :model do

  describe 'after_commit callbacks' do
    before(:each) do
      @account.features.freddy_skillsets.destroy
      @account.clear_account_features_cache
      @account.reload
    end

    context '#feature create' do
      it 'calls ConfigService#seed_configs' do
        config_service = instance_double(::SkillCore::Skillsets::ConfigService, seed_configs: true)
        expect(::SkillCore::Skillsets::ConfigService).to receive(:new).with(account: @account).and_return(config_service)
        expect(config_service).to receive(:seed_configs)

        @account.features.freddy_skillsets.create
      end
    end

    context '#feature destroy' do
      it 'calls ConfigService#delete_configs on feature destroy' do
        config_service = instance_double(::SkillCore::Skillsets::ConfigService, seed_configs: true, delete_configs: true)
        allow(::SkillCore::Skillsets::ConfigService).to receive(:new).with(account: @account).and_return(config_service)

        feature = @account.features.freddy_skillsets.create

        expect(config_service).to receive(:delete_configs)
        feature.destroy
      end
    end
  end

  describe '#trigger_post_signup_callbacks' do
    let(:feature) { @account.features.freddy_skillsets.create }

    it 'invokes ConfigService#create_configs when feature is created' do
      config_service = instance_double(::SkillCore::Skillsets::ConfigService, seed_configs: true)
      allow(::SkillCore::Skillsets::ConfigService).to receive(:new).with(account: @account).and_return(config_service)
      allow(config_service).to receive(:seed_configs)

      feature.trigger_post_signup_callbacks

      expect(config_service).to have_received(:seed_configs).twice
    end
  end

  describe '#destroy_skillset_configs' do
    it 'invokes ConfigService#delete_configs when feature is destroyed' do
      @account.features.freddy_skillsets.destroy
      @account.clear_account_features_cache
      @account.reload

      config_service = instance_double(::SkillCore::Skillsets::ConfigService, seed_configs: true, delete_configs: true)
      allow(::SkillCore::Skillsets::ConfigService).to receive(:new).with(account: @account).and_return(config_service)
      expect(config_service).to receive(:delete_configs)

      feature = @account.features.freddy_skillsets.create
      feature.destroy
    end
  end
end
