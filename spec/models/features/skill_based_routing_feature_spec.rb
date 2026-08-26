# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SkillBasedRoutingFeature, type: :model do

  context 'after_commit callbacks' do
    before(:each) do
      @account.features.skill_based_routing.destroy
      @account.clear_account_features_cache
      @account.reload
    end

    it 'creates default skill config on create' do
      expected_defaults = { enabled: false, eligible: false, is_migration_done: false, is_computation_done: false }
      expect(::Config).to receive(:skill=).with(expected_defaults)
      @account.features.skill_based_routing.create
    end

    it 'destroys skill config on destroy' do
      config_double = instance_double('Config', destroy!: true)
      allow(::Config).to receive(:skill=) # prevent create callback from invoking config= on the double
      allow(::Config).to receive(:skill).and_return(config_double)

      feature = @account.features.skill_based_routing.create
      expect(config_double).to receive(:destroy!)
      feature.destroy
    end
  end

  context 'error handling' do
    it 'logs error when create_skill_config fails' do
      allow(::Config).to receive(:skill=).and_raise(StandardError, 'Config creation failed')
      allow(Rails.logger).to receive(:error)

      expect(Rails.logger).to receive(:error).with(/Failed to create skill config for account #{@account.id}: - Config creation failed/)

      @account.features.skill_based_routing.create
    end

    it 'logs error when destroy_skill_config fails' do
      config_double = instance_double('Config')
      allow(::Config).to receive(:skill=) # prevent create callback from invoking config= on the double
      allow(::Config).to receive(:skill).and_return(config_double)
      allow(config_double).to receive(:destroy!).and_raise(StandardError, 'Config destruction failed')
      allow(Rails.logger).to receive(:error)

      feature = @account.features.skill_based_routing.create

      expect(Rails.logger).to receive(:error).with(/Failed to destroy skill config for account #{@account.id}: - Config destruction failed/)

      feature.destroy
    end
  end

  describe '#push_feature_update_to_central' do
    let(:feature) { SkillBasedRoutingFeature.new }

    it 'merges args into central_properties and pushes update payload' do
      base_params = { central_properties: { foo: 'bar' }, central_changes: { model_changes: {} } }
      allow(feature).to receive(:collect_properties_v2).and_return(base_params.deep_dup)

      expect(feature).to receive(:push_to_central_v2) do |params|
        expect(params[:action]).to eq(:update)
        expect(params[:central_properties]).to include(foo: 'bar', enabled: true)
      end

      feature.push_feature_update_to_central(enabled: true)
    end
  end
end
