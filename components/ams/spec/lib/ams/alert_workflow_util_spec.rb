# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::AlertWorkflowUtil do
  describe 'when both alert_automator and alert_rules_migration is false' do
    before do
      allow_any_instance_of(Account).to receive(:alert_automator?).and_return(false)
      allow_any_instance_of(Account).to receive(:alert_rules_migration?).and_return(false)
    end

    it 'returns true for legacy AMS account' do
      expect(described_class.legacy_ams_account?).to be true
    end

    it 'returns false for alert rules migration account' do
      expect(described_class.alert_rules_migration_account?).to be false
    end

    it 'returns false for alert automator only account' do
      expect(described_class.alert_automator_only_account?).to be false
    end
  end

  describe 'when both alert_automator and alert_rules_migration is true' do
    before do
      allow_any_instance_of(Account).to receive(:alert_automator?).and_return(true)
      allow_any_instance_of(Account).to receive(:alert_rules_migration?).and_return(true)
    end

    it 'returns false for legacy AMS account' do
      expect(described_class.legacy_ams_account?).to be false
    end

    it 'returns true for alert rules migration account' do
      expect(described_class.alert_rules_migration_account?).to be true
    end

    it 'returns false for alert automator only account' do
      expect(described_class.alert_automator_only_account?).to be true
    end
  end

  describe 'when alert_automator is false and alert_rules_migration is true' do
    before do
      allow_any_instance_of(Account).to receive(:alert_automator?).and_return(false)
      allow_any_instance_of(Account).to receive(:alert_rules_migration?).and_return(true)
    end

    it 'returns false for legacy AMS account' do
      expect(described_class.legacy_ams_account?).to be false
    end

    it 'returns true for alert rules migration account' do
      expect(described_class.alert_rules_migration_account?).to be true
    end

    it 'returns false for alert automator only account' do
      expect(described_class.alert_automator_only_account?).to be false
    end
  end

  describe 'when alert_automator is true and alert_rules_migration is false' do
    before do
      allow_any_instance_of(Account).to receive(:alert_automator?).and_return(true)
      allow_any_instance_of(Account).to receive(:alert_rules_migration?).and_return(false)
    end

    it 'returns false for legacy AMS account' do
      expect(described_class.legacy_ams_account?).to be false
    end

    it 'returns false for alert rules migration account' do
      expect(described_class.alert_rules_migration_account?).to be false
    end

    it 'returns true for alert automator only account' do
      expect(described_class.alert_automator_only_account?).to be true
    end
  end
end
