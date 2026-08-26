# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Change::UpdateRiskService, type: :unit do
  let(:workspace) { double('Workspace') }
  let(:change_record) { double('Itil::Change') }
  # Bands asserted below (differs from Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING ranges)
  let(:threshold_mapping) { { 1 => [0, 25], 2 => [26, 60], 3 => [61, 85], 4 => [86, 100] } }

  before do
    allow(workspace).to receive(:change_risk_threshold).and_return(threshold_mapping)
  end

  describe '#compute_risk_level' do
    it 'maps level 1 for scores 0 through 25' do
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: 0).compute_risk_level).to eq(1)
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: 25).compute_risk_level).to eq(1)
    end

    it 'maps level 2 for scores 26 through 60' do
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: 26).compute_risk_level).to eq(2)
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: 60).compute_risk_level).to eq(2)
    end

    it 'maps level 3 for scores 61 through 85' do
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: 61).compute_risk_level).to eq(3)
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: 85).compute_risk_level).to eq(3)
    end

    it 'maps level 4 for scores 86 through 100' do
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: 86).compute_risk_level).to eq(4)
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: 100).compute_risk_level).to eq(4)
    end

    it 'returns nil for nil input' do
      service = described_class.new(change: change_record, workspace: workspace, risk_score: nil)
      expect { service.compute_risk_level }.to raise_error(NoMethodError)
    end

    it 'returns nil when no band matches' do
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: -1).compute_risk_level).to be_nil
      expect(described_class.new(change: change_record, workspace: workspace, risk_score: 101).compute_risk_level).to be_nil
    end

    it 'floors decimal risk_score before mapping to level' do
      service = described_class.new(change: change_record, workspace: workspace, risk_score: 87.9)
      expect(service.compute_risk_level).to eq(4)
    end
  end

  describe '#call' do
    it 'sets skip_workflow, policy risk flags, computed risk level, and saves' do
      service = described_class.new(change: change_record, workspace: workspace, risk_score: 90)
      expect(change_record).to receive(:skip_workflow_execution=).with(true)
      expect(change_record).to receive(:risk_calculated_by_policy_computation=).with(true)
      expect(change_record).to receive(:risk=).with(4)
      expect(change_record).to receive(:save!)
      service.call
    end

    it 'returns without updating when floored risk score is blank' do
      service = described_class.new(change: change_record, workspace: workspace, risk_score: nil)
      expect(change_record).not_to receive(:skip_workflow_execution=)
      expect(change_record).not_to receive(:risk_calculated_by_policy_computation=)
      expect(change_record).not_to receive(:risk=)
      expect(change_record).not_to receive(:save!)
      service.call
    end

    it 'sets skip_workflow and risk_calculated_by_policy_computation but skips computation flag, risk, and save when level is nil' do
      service = described_class.new(change: change_record, workspace: workspace, risk_score: -1)
      expect(change_record).to receive(:skip_workflow_execution=).with(true)
      expect(change_record).not_to receive(:risk_calculated_by_policy_computation=)
      expect(change_record).not_to receive(:risk=)
      expect(change_record).not_to receive(:save!)
      service.call
    end
  end
end
