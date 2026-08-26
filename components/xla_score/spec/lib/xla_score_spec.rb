# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe ::XlaScore, type: :unit do
  # `score_levels` is defined as an instance method on the XlaScore module;
  # the real consumers (e.g. XlaScoreComputationService) pick it up via
  # `include XlaScore`. We mirror that by building a tiny host class.
  let(:host_instance) do
    klass = Class.new { include ::XlaScore }
    klass.new
  end

  describe '#score_levels' do
    context 'when no account-level override exists' do
      before do
        allow(::Config).to receive(:get_object).with(:xla).and_return(nil)
      end

      it 'returns the built-in DEFAULT_XLA_SCORE_LEVELS' do
        expect(host_instance.score_levels).to eq(::XlaScore::DEFAULT_XLA_SCORE_LEVELS)
      end
    end

    context 'when Config returns an object without the xla_score_levels key' do
      before do
        fake_config = double('xla_config', config: {})
        allow(::Config).to receive(:get_object).with(:xla).and_return(fake_config)
      end

      it 'falls back to DEFAULT_XLA_SCORE_LEVELS' do
        expect(host_instance.score_levels).to eq(::XlaScore::DEFAULT_XLA_SCORE_LEVELS)
      end
    end

    context 'when Config returns account-specific overrides' do
      let(:overrides) do
        {
          poor: { lower_bound: 0, upper_bound: 20 },
          average: { lower_bound: 21, upper_bound: 40 },
          good: { lower_bound: 41, upper_bound: 70 },
          excellent: { lower_bound: 71, upper_bound: 100 }
        }
      end

      before do
        fake_config = double('xla_config', config: { 'xla_score_levels' => overrides })
        allow(::Config).to receive(:get_object).with(:xla).and_return(fake_config)
      end

      it 'returns the overridden bands' do
        expect(host_instance.score_levels).to eq(overrides)
      end
    end

    context 'when overrides are present but blank' do
      before do
        fake_config = double('xla_config', config: { 'xla_score_levels' => {} })
        allow(::Config).to receive(:get_object).with(:xla).and_return(fake_config)
      end

      it 'falls back to DEFAULT_XLA_SCORE_LEVELS (presence guard)' do
        expect(host_instance.score_levels).to eq(::XlaScore::DEFAULT_XLA_SCORE_LEVELS)
      end
    end

    context 'memoization (per-instance caching introduced alongside the xla Config lookup)' do
      it 'hits Config exactly once per instance and caches the result' do
        fake_config = double('xla_config', config: { 'xla_score_levels' => { poor: { lower_bound: 0, upper_bound: 10 } } })
        allow(::Config).to receive(:get_object).with(:xla).and_return(fake_config)

        first  = host_instance.score_levels
        second = host_instance.score_levels

        expect(second).to equal(first) # same object in memory
        expect(::Config).to have_received(:get_object).with(:xla).once
      end

      it 'returns the cached DEFAULT value even if Config subsequently changes' do
        allow(::Config).to receive(:get_object).with(:xla).and_return(nil)
        first = host_instance.score_levels
        expect(first).to eq(::XlaScore::DEFAULT_XLA_SCORE_LEVELS)

        # Flip the stub to simulate a later cache change; the cached value wins.
        overrides = { poor: { lower_bound: 0, upper_bound: 99 } }
        allow(::Config).to receive(:get_object).with(:xla).and_return(double('cfg', config: { 'xla_score_levels' => overrides }))
        expect(host_instance.score_levels).to eq(::XlaScore::DEFAULT_XLA_SCORE_LEVELS)
      end

      it 'memoizes per-instance (independent hosts do not share cache)' do
        allow(::Config).to receive(:get_object).with(:xla).and_return(nil)
        klass = Class.new { include ::XlaScore }
        instance_a = klass.new
        instance_b = klass.new

        instance_a.score_levels
        instance_b.score_levels

        # Each instance triggers its own Config lookup the first time.
        expect(::Config).to have_received(:get_object).with(:xla).twice
      end
    end
  end

  describe 'module constants' do
    it 'exposes DEFAULT_THEME_SCORE = 100' do
      expect(described_class::DEFAULT_THEME_SCORE).to eq(100)
    end

    it 'exposes SCORE_LEVEL_ENUM with four bands in ascending order' do
      expect(described_class::SCORE_LEVEL_ENUM).to eq(poor: 0, average: 1, good: 2, excellent: 3)
    end

    it 'exposes protips-related tuning constants' do
      expect(described_class::MAX_PROTIPS).to eq(4)
      expect(described_class::AT_RISK_RATIO).to eq(0.8)
      expect(described_class::PROTIP_STATE_PRIORITY[XlaScore::STATE_AT_RISK]).to eq(0)
      expect(described_class::PROTIP_STATE_PRIORITY[XlaScore::STATE_STABLE]).to eq(3)
      expect(described_class::PROTIP_STATE_PRIORITY).not_to have_key(XlaScore::STATE_BONUS)
    end
  end
end
