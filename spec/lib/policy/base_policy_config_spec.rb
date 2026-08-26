# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe ::Policy::BasePolicyConfig, type: :unit do
  # A minimal entity-specific config for exercising the base contract.
  let(:test_blueprint) do
    Class.new do
      def self.render_as_hash(entity, view:)
        { id: entity[:id], view: view, name: entity[:name] }
      end
    end
  end

  let(:test_config) do
    bp = test_blueprint
    Module.new.tap do |m|
      m.extend described_class
      m.define_singleton_method(:module_type) { :test_entity }
      m.define_singleton_method(:policy_type) { :test_policy }
      m.define_singleton_method(:blueprint) { bp }
      m.define_singleton_method(:blueprint_view) { :policy_match }
      m.define_singleton_method(:entity_metrics_builder) { Class.new }
    end
  end

  describe '#should_evaluate?' do
    it 'returns true for new records' do
      entity = double('Entity', new_record?: true)
      expect(test_config.should_evaluate?(entity)).to be true
    end

    it 'returns true when condition fields changed (via the default true return)' do
      entity = double('Entity', new_record?: false)
      expect(test_config.should_evaluate?(entity)).to be true
    end

    it 'returns nil/false when a subclass returns false from condition_fields_changed?' do
      restrictive = test_config.clone
      restrictive.define_singleton_method(:condition_fields_changed?) { |_e| false }
      entity = double('Entity', new_record?: false)
      expect(restrictive.should_evaluate?(entity)).to be_falsey
    end
  end

  describe '#condition_fields_changed?' do
    it 'returns true by default' do
      expect(test_config.condition_fields_changed?(double('e'))).to be true
    end
  end

  describe '#build_entity_hash' do
    it 'merges blueprint render + custom_fields_hash' do
      entity = { id: 77, name: 'Kernel panic' }
      restrictive = test_config.clone
      restrictive.define_singleton_method(:custom_fields_hash) do |_e|
        { 'cf_101' => 'extra' }
      end

      hash = restrictive.build_entity_hash(entity)
      expect(hash).to include(id: 77, view: :policy_match, name: 'Kernel panic', 'cf_101' => 'extra')
    end

    it 'custom_fields_hash defaults to empty hash' do
      entity = { id: 1, name: 'X' }
      expect(test_config.build_entity_hash(entity)).to eq(id: 1, view: :policy_match, name: 'X')
    end
  end

  describe '#should_compute_score?' do
    it 'returns true by default so configs for entities that never go terminal need no override' do
      expect(test_config.should_compute_score?(double('e'))).to be true
    end
  end

  describe 'abstract hooks raise when not implemented' do
    let(:bare) do
      Module.new.tap { |m| m.extend described_class }
    end

    it 'raises for module_type' do
      expect { bare.module_type }.to raise_error(NotImplementedError, /module_type/)
    end

    it 'raises for policy_type' do
      expect { bare.policy_type }.to raise_error(NotImplementedError, /policy_type/)
    end

    it 'raises for blueprint' do
      expect { bare.blueprint }.to raise_error(NotImplementedError, /blueprint/)
    end

    it 'raises for blueprint_view' do
      expect { bare.blueprint_view }.to raise_error(NotImplementedError, /blueprint_view/)
    end

    it 'raises for entity_metrics_builder' do
      expect { bare.entity_metrics_builder }.to raise_error(NotImplementedError, /entity_metrics_builder/)
    end
  end
end
