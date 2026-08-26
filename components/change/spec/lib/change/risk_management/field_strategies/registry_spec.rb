# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Change::RiskManagement::FieldStrategies::Registry, type: :unit do
  let(:context_profile) { Change::RiskManagement::Constants::CONTEXT_TYPE_PROFILE }
  let(:context_policy) { Change::RiskManagement::Constants::CONTEXT_TYPE_POLICY }

  around do |example|
    described_class.reset!
    example.run
    described_class.reset!
  end

  let(:custom_strategy_class) do
    Class.new(Change::RiskManagement::FieldStrategies::Base) do
      def included_categories
        []
      end

      def include_risk_assessment_fields?
        false
      end

      def context_type
        'custom'
      end
    end
  end

  it 'keeps strategy state on STORAGE with strategies accessor' do
    expect(described_class::STORAGE).to respond_to(:strategies, :strategies=)
  end

  describe '.strategy_for' do
    it 'returns ProfileStrategy for profile context' do
      expect(described_class.strategy_for(context_profile)).to eq(
        Change::RiskManagement::FieldStrategies::ProfileStrategy
      )
    end

    it 'returns PolicyStrategy for policy context' do
      expect(described_class.strategy_for(context_policy)).to eq(
        Change::RiskManagement::FieldStrategies::PolicyStrategy
      )
    end

    it 'raises for unknown context_type with sorted supported keys in the message' do
      expect { described_class.strategy_for('unknown') }.to raise_error(
        ArgumentError,
        'Unknown context_type: unknown. Supported types: policy, profile'
      )
    end
  end

  describe '.register' do
    it 'adds a strategy for a new context type' do
      described_class.register('custom', custom_strategy_class)
      expect(described_class.strategy_for('custom')).to eq(custom_strategy_class)
    end

    it 'rejects classes that do not inherit Base' do
      expect do
        described_class.register('bad', Class.new)
      end.to raise_error(ArgumentError, /must inherit/)
    end
  end

  describe '.registered?' do
    it 'is true for built-in types' do
      expect(described_class.registered?(context_profile)).to be(true)
      expect(described_class.registered?(context_policy)).to be(true)
    end

    it 'is false for unknown types' do
      expect(described_class.registered?('nope')).to be(false)
    end
  end

  describe '.registered_types' do
    it 'includes default context keys' do
      expect(described_class.registered_types).to contain_exactly(context_profile, context_policy)
    end
  end

  describe '.reset!' do
    it 'clears custom registrations and restores defaults' do
      described_class.register('custom', custom_strategy_class)
      expect(described_class.registered?('custom')).to be(true)

      described_class.reset!

      expect(described_class.registered?('custom')).to be(false)
      expect(described_class.registered_types).to contain_exactly(context_profile, context_policy)
    end
  end
end
