# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AuditLog::Transformers::PriorityMatrix do
  shared_examples :priority_matrix do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join("spec/audit_log/priority_matrix/input/#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join("spec/audit_log/priority_matrix/output/#{action}.json"))) }

    it "should match the transformation" do
      priority_matrix = described_class.new(case_inputs.deep_symbolize_keys!)
      actual_result = priority_matrix.transform&.dig(:changes)
      if expected_result.is_a?(Array)
        expect(actual_result).to match_array(expected_result)
      else
        expect(actual_result).to eq(expected_result)
      end
    end
  end

  describe "update" do
    it_behaves_like :priority_matrix, 'priority_matrix_update'
    it_behaves_like :priority_matrix, 'priority_matrix_impact'
    it_behaves_like :priority_matrix, 'priority_matrix_enabled'
    it_behaves_like :priority_matrix, 'priority_matrix_single_update'
  end

  describe '#process_change' do
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec/audit_log/priority_matrix/input/priority_matrix_update.json'))) }
    let(:priority_matrix_transformer) { described_class.new(case_inputs.deep_symbolize_keys!) }

    context 'when attribute is :impact_switch' do
      let(:state_change) { [false, true] }

      it "transforms the impact_switch change to enabled format" do
        result = priority_matrix_transformer.send(:process_change, :impact_switch, state_change)
        expect(result).to eq('Set Asset Impact <strong>Enabled</strong>')
      end
    end

    context 'when attribute is :enabled' do
      let(:state_change) { [true, false] }

      it "transforms the enabled change to human-readable format" do
        result = priority_matrix_transformer.send(:process_change, :enabled, state_change)
        expect(result).to eq('Set Priority Matrix <strong>Disabled</strong>')
      end
    end

    context 'when there are no changes in priority' do
      let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec/audit_log/priority_matrix/input/priority_matrix_single_update.json'))) }
      let(:priority_matrix_transformer) { described_class.new(case_inputs.deep_symbolize_keys!) }
      let(:state_change) { ['{"priority_1": 1}', '{"priority_1": 1}'] }

      it "returns an empty array when no priority values are changed" do
        result = priority_matrix_transformer.send(:extract_priority_values, state_change)
        expect(result).to eq([])
      end
    end
  end
end
