# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RiskProfiles::ScoreCalculationService, type: :model do
  let(:entity_hash) { { priority: 4, impact: 2 }.with_indifferent_access }

  let(:priority_conditions) do
    {
      'condition_groups' => [
        { 'score' => 4, 'match_type' => 'all', 'conditions' => [{ 'name' => 'priority', 'value' => '4', 'operator' => 'is' }] },
        { 'score' => 5, 'match_type' => 'all', 'conditions' => [{ 'name' => 'priority', 'value' => '1', 'operator' => 'is' }] }
      ]
    }
  end

  let(:impact_conditions) do
    {
      'condition_groups' => [
        { 'score' => 2, 'match_type' => 'all', 'conditions' => [{ 'name' => 'impact', 'value' => '2', 'operator' => 'is' }] },
        { 'score' => 5, 'match_type' => 'all', 'conditions' => [{ 'name' => 'impact', 'value' => '1', 'operator' => 'is' }] }
      ]
    }
  end

  let(:field_conditions) { { 'priority' => priority_conditions, 'impact' => impact_conditions } }
  let(:weightage) { { 'priority' => 70, 'impact' => 30 } }

  let(:risk_profile_workspace) do
    double('Workspace',
           memoized_change_lookup_fields: {},
           memoized_change_multi_lookup_fields: {})
  end

  let(:risk_profile) do
    rp = double('RiskProfile', workspace_id: 1, workspace: risk_profile_workspace)
    allow(rp).to receive(:field_conditions).and_return(field_conditions)
    allow(rp).to receive(:weightage_distribution).and_return(weightage)
    rp
  end

  before do
    allow(Va::HashBasedNestedConditionEvaluator).to receive(:new).and_wrap_original do |_method, entity, _match_type|
      evaluator = double('Evaluator')
      allow(evaluator).to receive(:process_block) do |conditions|
        condition = conditions.first
        entity[condition['name']].to_s == condition['value']
      end
      evaluator
    end
  end

  describe '#call' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Computes weighted overall score
    it 'calculates the weighted risk score' do
      result = described_class.new(entity_hash: entity_hash, risk_profile: risk_profile).call

      # priority: matching=4, max=5, weight=70 → 70*4=280, 70*5=350
      # impact:   matching=2, max=5, weight=30 → 30*2=60, 30*5=150
      # overall = (280+60) / (350+150) = 340/500 = 0.68
      expect(result.score).to eq(0.68)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Returns sorted flat array of matched conditions
    it 'returns risk_score_details as sorted array of matched conditions' do
      result = described_class.new(entity_hash: entity_hash, risk_profile: risk_profile).call

      expect(result.risk_score_details).to eq([
        { 'name' => 'priority', 'value' => '4', 'operator' => 'is' },
        { 'name' => 'impact', 'value' => '2', 'operator' => 'is' }
      ])
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Unmatched factors are excluded from the array
    it 'excludes factors where no condition matched' do
      partial_entity = { priority: 4, impact: 99 }.with_indifferent_access
      result = described_class.new(entity_hash: partial_entity, risk_profile: risk_profile).call

      expect(result.risk_score_details).to eq([
        { 'name' => 'priority', 'value' => '4', 'operator' => 'is' }
      ])
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: No conditions match any factor
    it 'returns empty array when nothing matches' do
      no_match_entity = { priority: 99, impact: 99 }.with_indifferent_access
      result = described_class.new(entity_hash: no_match_entity, risk_profile: risk_profile).call

      expect(result.risk_score_details).to eq([])
    end

    context 'when field_conditions is empty' do
      let(:field_conditions) { {} }

      # Classification: Medium Importance
      # Type: Edge Case
      # Scenario: Empty profile returns zero score
      it 'returns 0.0 score' do
        result = described_class.new(entity_hash: entity_hash, risk_profile: risk_profile).call

        expect(result.score).to eq(0.0)
        expect(result.risk_score_details).to eq([])
      end
    end
  end

  describe 'validation' do
    it 'raises ArgumentError when entity is nil' do
      expect do
        described_class.new(entity_hash: nil, risk_profile: risk_profile)
      end.to raise_error(ArgumentError, 'Entity cannot be nil')
    end

    it 'raises ArgumentError when risk_profile is nil' do
      expect do
        described_class.new(entity_hash: entity_hash, risk_profile: nil)
      end.to raise_error(ArgumentError, 'Risk profile cannot be nil')
    end
  end
end
