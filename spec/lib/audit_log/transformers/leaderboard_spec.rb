# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AuditLog::Transformers::Leaderboard do
  shared_examples :leaderboard do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join("spec/audit_log/leaderboard/input/#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join("spec/audit_log/leaderboard/output/#{action}.json"))) }

    it "should match the transformation" do
      leaderboard = described_class.new(case_inputs.deep_symbolize_keys!)
      actual_result = leaderboard.transform&.dig(:changes)
      if expected_result.is_a?(Array)
        expect(actual_result).to match_array(expected_result)
      else
        expect(actual_result).to eq(expected_result)
      end
    end
  end

  describe "update" do
    it_behaves_like :leaderboard, 'scoreboard_rating_update'
    it_behaves_like :leaderboard, 'scoreboard_level_update'
  end

  describe '#initialize' do
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join("spec/audit_log/leaderboard/input/scoreboard_rating_update.json"))) }
    let(:leaderboard) { described_class.new(case_inputs.deep_symbolize_keys!) }
    let(:previous_val) { 10 }
    let(:new_val) { 20 }

    it 'sets @key based on the resolution_speed' do
      expect(leaderboard.instance_variable_get(:@key)).to eq('happy_customer')
    end

    it 'sets @name correctly' do
      # Assuming I18n translation for 'happy_customer' is present
      expect(leaderboard.instance_variable_get(:@name)).to eq(I18n.t("admin.gamification.gamification_settings.happy_customer"))
    end
  end

  describe '#process_change' do
    let(:previous_val) { 10 }
    let(:new_val) { 20 }

    context 'when sub_module is :scoreboardlevel' do
      let(:case_inputs) { JSON.parse(File.read(Rails.root.join("spec/audit_log/leaderboard/input/scoreboard_level_update.json"))) }
      let(:leaderboard) { described_class.new(case_inputs.deep_symbolize_keys!) }

      it 'calls generate_scoreboardlevel_update' do
        expect(leaderboard).to receive(:generate_scoreboardlevel_update).with(previous_val, new_val)
        leaderboard.send(:process_change, previous_val, new_val)
      end
    end

    context 'when sub_module is :scoreboardrating' do
      let(:case_inputs) { JSON.parse(File.read(Rails.root.join("spec/audit_log/leaderboard/input/scoreboard_rating_update.json"))) }
      let(:leaderboard) { described_class.new(case_inputs.deep_symbolize_keys!) }

      it 'calls generate_scoreboardrating_update' do
        expect(leaderboard).to receive(:generate_scoreboardrating_update).with(previous_val, new_val)
        leaderboard.send(:process_change, previous_val, new_val)
      end
    end

    context 'when sub_module is not :scoreboardlevel or :scoreboardrating' do
      let(:case_inputs) { JSON.parse(File.read(Rails.root.join("spec/audit_log/leaderboard/input/quest_update.json"))) }
      let(:leaderboard) { described_class.new(case_inputs.deep_symbolize_keys!) }

      it 'calls generate_generic_update' do
        expect(leaderboard).to receive(:generate_generic_update).with(previous_val, new_val)
        leaderboard.send(:process_change, previous_val, new_val)
      end
    end
  end

  describe '#resolve_scoreboardrating_attributes' do
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join("spec/audit_log/leaderboard/input/scoreboard_rating_update.json"))) }
    let(:leaderboard) { described_class.new(case_inputs.deep_symbolize_keys!) }

    context 'when @key is fast_resolution' do
      it 'returns the correct attribute names' do
        expect(leaderboard.send(:resolve_scoreboardrating_attributes)).to eq(['Bonus Points', 'Happy Customer'])
      end
    end

    context 'when @key is another resolution' do
      before do
        leaderboard.instance_variable_set(:@key, 'ontime_resolution')
        allow(I18n).to receive(:t).with('audit_log.jolt_common.module.leaderboard.label.points').and_return('Award Points')
        allow(I18n).to receive(:t).with('admin.gamification.gamification_settings.ontime_resolution').and_return('Ontime Resolution')
      end

      it 'returns the correct attribute names' do
        expect(leaderboard.send(:resolve_scoreboardrating_attributes)).to eq(['Award Points', 'Ontime Resolution'])
      end
    end
  end

  describe '#generate_generic_update' do
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join("spec/audit_log/leaderboard/input/scoreboard_rating_update.json"))) }
    let(:leaderboard) { described_class.new(case_inputs.deep_symbolize_keys!) }
    let(:previous_val) { 10 }
    let(:new_val) { 20 }

    it 'returns the correct update message' do
      result = leaderboard.send(:generate_generic_update, previous_val, new_val)
      expect(result).to eq('Modified Happy Customer from <strong>10</strong> to <strong>20</strong>') # Assuming @name is set correctly
    end
  end
end
