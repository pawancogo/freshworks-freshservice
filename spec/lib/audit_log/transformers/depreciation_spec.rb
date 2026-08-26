# frozen_string_literal: true

require 'spec_helper'
RSpec.describe AuditLog::Transformers::Depreciation do
  shared_examples :asset_depreciation_transformer do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join("spec/audit_log/asset_depreciation/input/#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join("spec/audit_log/asset_depreciation/output/#{action}.json"))) }

    it "should match the transformation" do
      asset_depreciation_transformer = described_class.new(case_inputs.deep_symbolize_keys!)
      actual_result = asset_depreciation_transformer.transform&.dig(:changes)
      if expected_result.is_a?(Array)
        expect(actual_result).to match_array(expected_result)
      else
        expect(actual_result).to eq(expected_result)
      end
    end
  end

  describe "create" do
    it_behaves_like :asset_depreciation_transformer, 'asset_depreciation_create'
    it_behaves_like :asset_depreciation_transformer, 'asset_depreciation_create_nil_name'
    it_behaves_like :asset_depreciation_transformer, 'asset_depreciation_create_nil_desc'
    it_behaves_like :asset_depreciation_transformer, 'asset_depreciation_create_nil_deptype'
    it_behaves_like :asset_depreciation_transformer, 'asset_depreciation_create_nil_months'
  end

  describe "update" do
    it_behaves_like :asset_depreciation_transformer, 'asset_depreciation_update'
  end

  describe "destroy" do
    it_behaves_like :asset_depreciation_transformer, 'asset_depreciation_destroy'
  end

  describe '#humanize_update' do
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec/audit_log/asset_depreciation/input/asset_depreciation_update.json'))) }
    let(:depreciation_transformer) { described_class.new(case_inputs.deep_symbolize_keys!) }
    let(:humanized_changes) { [] }

    context 'when changes is blank' do
      let(:changes) { {} }

      it 'returns an empty array' do
        result = depreciation_transformer.humanize_update(humanized_changes, changes)
        expect(result).to eq([])
      end
    end

    context 'when changes[:months] is not present' do
      let(:changes) { { name: ['Test', 'Test 1'] } }

      it 'adds the processed duration change to humanized_changes' do
        depreciation_transformer.humanize_update(humanized_changes, changes)
        expect(humanized_changes).to include(["Modified Name from <strong>Test</strong> to <strong>Test 1</strong>"])
      end
    end

    context 'when changes[:months] is present' do
      let(:changes) { { months: [24, 36] } }  # Simulating a change in months

      before do
        allow(depreciation_transformer).to receive(:process_duration_change).with([24, 36]).and_return('Duration changed from 2 years to 3 years')
      end

      it 'adds the processed duration change to humanized_changes' do
        depreciation_transformer.humanize_update(humanized_changes, changes)
        expect(humanized_changes).to include(['Duration changed from 2 years to 3 years'])
      end
    end
  end
end
