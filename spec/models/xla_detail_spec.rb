# frozen_string_literal: true

require_relative '../spec_helper'

# Introspection-only spec for XlaDetail. Avoids instantiating the AR model
# (which triggers schema loading from the test DB) by asserting on the class
# definition: constants, associations, and callback registrations.
RSpec.describe XlaDetail, type: :model do
  describe 'constants' do
    it 'defaults scores to 100' do
      expect(described_class::SCORE_DEFAULT).to eq(100)
    end

    it 'lists all four score columns' do
      expect(described_class::XLA_SCORE_KEYS).to contain_exactly(
        :reliability_score, :effort_score, :quality_score, :xla_score
      )
    end
  end

  describe 'table configuration' do
    it 'binds to the xla_details table' do
      expect(described_class.table_name).to eq('xla_details')
    end

    it 'uses id as the primary key' do
      expect(described_class.primary_key).to eq('id')
    end
  end

  describe 'associations' do
    it 'belongs to an account' do
      expect(described_class.reflect_on_association(:account)).to be_present
    end

    it 'belongs polymorphically to xla_entity' do
      reflection = described_class.reflect_on_association(:xla_entity)
      expect(reflection).to be_present
      expect(reflection.options[:polymorphic]).to eq(true)
    end
  end

  describe 'before_validation callback chain' do
    it 'registers set_default_scores_and_levels' do
      filters = described_class._validation_callbacks.map(&:filter)
      expect(filters).to include(:set_default_scores_and_levels)
    end
  end

  describe 'set_default_scores_and_levels (score part)' do
    it 'fills nil XLA_SCORE_KEYS with SCORE_DEFAULT and leaves non-nil intact' do
      record = described_class.allocate
      current_values = { xla_score: nil, reliability_score: 50, quality_score: nil, effort_score: 0 }

      # `set_default_scores_and_levels` only uses `self[col]` / `self[col]=` for scores and levels;
      # stub that shape without full AR so we can assert the hash the method mutates.
      record.define_singleton_method(:[]) { |k| current_values[k] }
      record.define_singleton_method(:[]=) { |k, v| current_values[k] = v }

      record.send(:set_default_scores_and_levels)

      # Nil score columns become SCORE_DEFAULT (100), non-nil untouched (including 0).
      expect(current_values[:xla_score]).to eq(100)
      expect(current_values[:reliability_score]).to eq(50)
      expect(current_values[:quality_score]).to eq(100)
      expect(current_values[:effort_score]).to eq(0)
    end
  end

  describe 'set_default_scores_and_levels (level part)' do
    it 'fills nil XLA_SCORE_LEVEL_KEYS with SCORE_LEVEL_DEFAULT and leaves non-nil intact' do
      record = described_class.allocate
      current_values = {
        xla_score_level: nil,
        reliability_score_level: 1,
        quality_score_level: nil,
        effort_score_level: 0
      }

      record.define_singleton_method(:[]) { |k| current_values[k] }
      record.define_singleton_method(:[]=) { |k, v| current_values[k] = v }

      record.send(:set_default_scores_and_levels)

      expect(current_values[:xla_score_level]).to eq(described_class::SCORE_LEVEL_DEFAULT)
      expect(current_values[:reliability_score_level]).to eq(1)
      expect(current_values[:quality_score_level]).to eq(described_class::SCORE_LEVEL_DEFAULT)
      expect(current_values[:effort_score_level]).to eq(0)
    end
  end

  describe '#meta' do
    it 'returns {} when persisted meta is blank' do
      [nil, '', '   '].each do |blank_meta|
        record = described_class.allocate
        record.define_singleton_method(:[]) { |k| (k.to_sym == :meta) ? blank_meta : nil }

        expect(record.meta).to eq({}),
          "expected meta #{blank_meta.inspect} to short-circuit via blank? to {}"
      end
    end

    it 'parses a JSON string column and returns indifferent access' do
      record = described_class.allocate
      json = { 'theme' => 'dark', 'n' => 2 }.to_json
      record.define_singleton_method(:[]) { |k| (k.to_sym == :meta) ? json : nil }

      m = record.meta
      expect(m[:theme]).to eq('dark')
      expect(m['n']).to eq(2)
    end

    it 'returns indifferent access when meta is already a Hash' do
      record = described_class.allocate
      h = { 'foo' => 1, bar: 2 }
      record.define_singleton_method(:[]) { |k| (k.to_sym == :meta) ? h : nil }

      m = record.meta
      expect(m[:foo]).to eq(1)
      expect(m['bar']).to eq(2)
    end
  end
end
