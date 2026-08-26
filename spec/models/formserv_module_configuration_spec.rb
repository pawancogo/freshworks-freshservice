# frozen_string_literal: true

require 'spec_helper'

# Classification: High Importance
# Type: Unit Test
# Scenario: FormservModuleConfiguration model for managing read/write modes
# Impact: Controls dual-write strategy for ActiveRecord/Formserv migration
RSpec.describe FormservModuleConfiguration, type: :model do
  let_it_be(:account) { Account.current }

  describe 'associations' do
    it { is_expected.to belong_to(:account) }
  end

  describe 'validations' do
    subject { described_class.new(account_id: account.id, module_name: 'test_module') }

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Validate required fields
    # Impact: Data integrity for configuration records
    it { is_expected.to validate_presence_of(:module_name) }
    it { is_expected.to validate_presence_of(:account_id) }

    context 'uniqueness validation' do
      let!(:existing_config) do
        described_class.create!(account_id: account.id, module_name: 'unique_module')
      end

      it 'prevents duplicate module_name for same account' do
        duplicate = described_class.new(account_id: account.id, module_name: 'unique_module')
        expect(duplicate).not_to be_valid
        expect(duplicate.errors[:module_name]).to be_any { |msg| msg.include?('already been taken') }
      end

      it 'allows different module_name for same account' do
        config = described_class.new(account_id: account.id, module_name: 'different_module')
        expect(config).to be_valid
      end

      it 'validates uniqueness scoped to account_id' do
        expect(described_class.validators_on(:module_name)).to include(
          an_object_having_attributes(
            class: ActiveRecord::Validations::UniquenessValidator,
            options: hash_including(scope: :account_id)
          )
        )
      end
    end
  end

  describe 'constants' do
    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Verify constant values for mode configuration
    # Impact: Ensures consistent mode values across codebase
    describe 'write mode constants' do
      it 'defines MODE_ACTIVE_RECORD as 0' do
        expect(described_class::MODE_ACTIVE_RECORD).to eq(0)
      end

      it 'defines MODE_BOTH as 1' do
        expect(described_class::MODE_BOTH).to eq(1)
      end

      it 'defines MODE_FORMSERV as 2' do
        expect(described_class::MODE_FORMSERV).to eq(2)
      end
    end

    describe 'read mode constants' do
      it 'defines READ_MODE_ACTIVE_RECORD as 0' do
        expect(described_class::READ_MODE_ACTIVE_RECORD).to eq(0)
      end

      it 'defines READ_MODE_FORMSERV as 1' do
        expect(described_class::READ_MODE_FORMSERV).to eq(1)
      end
    end
  end

  describe 'write mode methods' do
    let(:config) { described_class.new(account_id: account.id, module_name: 'test') }

    describe '#write_mode_active_record_only?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Check if write mode is ActiveRecord only
      # Impact: Controls whether writes go to legacy storage
      it 'returns true when write_mode is MODE_ACTIVE_RECORD' do
        config.write_mode = described_class::MODE_ACTIVE_RECORD
        expect(config.write_mode_active_record_only?).to be true
      end

      it 'returns false when write_mode is MODE_BOTH' do
        config.write_mode = described_class::MODE_BOTH
        expect(config.write_mode_active_record_only?).to be false
      end

      it 'returns false when write_mode is MODE_FORMSERV' do
        config.write_mode = described_class::MODE_FORMSERV
        expect(config.write_mode_active_record_only?).to be false
      end
    end

    describe '#write_mode_both?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Check if write mode is dual-write
      # Impact: Controls dual-write for migration validation
      it 'returns true when write_mode is MODE_BOTH' do
        config.write_mode = described_class::MODE_BOTH
        expect(config.write_mode_both?).to be true
      end

      it 'returns false when write_mode is MODE_ACTIVE_RECORD' do
        config.write_mode = described_class::MODE_ACTIVE_RECORD
        expect(config.write_mode_both?).to be false
      end

      it 'returns false when write_mode is MODE_FORMSERV' do
        config.write_mode = described_class::MODE_FORMSERV
        expect(config.write_mode_both?).to be false
      end
    end

    describe '#write_mode_formserv_only?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Check if write mode is Formserv only
      # Impact: Controls whether writes go only to new storage
      it 'returns true when write_mode is MODE_FORMSERV' do
        config.write_mode = described_class::MODE_FORMSERV
        expect(config.write_mode_formserv_only?).to be true
      end

      it 'returns false when write_mode is MODE_ACTIVE_RECORD' do
        config.write_mode = described_class::MODE_ACTIVE_RECORD
        expect(config.write_mode_formserv_only?).to be false
      end

      it 'returns false when write_mode is MODE_BOTH' do
        config.write_mode = described_class::MODE_BOTH
        expect(config.write_mode_formserv_only?).to be false
      end
    end

    describe '#write_mode_formserv?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Check if writes should go to Formserv (modes 1 or 2)
      # Impact: Determines if Formserv write path is active
      it 'returns true when write_mode is MODE_BOTH (first branch of ||)' do
        config.write_mode = described_class::MODE_BOTH
        expect(config.write_mode_formserv?).to be true
      end

      it 'returns true when write_mode is MODE_FORMSERV (second branch of ||)' do
        config.write_mode = described_class::MODE_FORMSERV
        expect(config.write_mode_formserv?).to be true
      end

      it 'returns false when write_mode is MODE_ACTIVE_RECORD' do
        config.write_mode = described_class::MODE_ACTIVE_RECORD
        expect(config.write_mode_formserv?).to be false
      end
    end

    describe '#write_mode_active_record?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Check if writes should go to ActiveRecord (modes 0 or 1)
      # Impact: Determines if ActiveRecord write path is active
      it 'returns true when write_mode is MODE_ACTIVE_RECORD (first branch of ||)' do
        config.write_mode = described_class::MODE_ACTIVE_RECORD
        expect(config.write_mode_active_record?).to be true
      end

      it 'returns true when write_mode is MODE_BOTH (second branch of ||)' do
        config.write_mode = described_class::MODE_BOTH
        expect(config.write_mode_active_record?).to be true
      end

      it 'returns false when write_mode is MODE_FORMSERV' do
        config.write_mode = described_class::MODE_FORMSERV
        expect(config.write_mode_active_record?).to be false
      end
    end
  end

  describe 'read mode methods' do
    let(:config) { described_class.new(account_id: account.id, module_name: 'test') }

    describe '#read_mode_formserv?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Check if reads should come from Formserv
      # Impact: Controls read source during migration
      it 'returns true when read_mode is READ_MODE_FORMSERV' do
        config.read_mode = described_class::READ_MODE_FORMSERV
        expect(config.read_mode_formserv?).to be true
      end

      it 'returns false when read_mode is READ_MODE_ACTIVE_RECORD' do
        config.read_mode = described_class::READ_MODE_ACTIVE_RECORD
        expect(config.read_mode_formserv?).to be false
      end
    end

    describe '#read_mode_active_record?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Check if reads should come from ActiveRecord
      # Impact: Controls read source during migration
      it 'returns true when read_mode is READ_MODE_ACTIVE_RECORD' do
        config.read_mode = described_class::READ_MODE_ACTIVE_RECORD
        expect(config.read_mode_active_record?).to be true
      end

      it 'returns false when read_mode is READ_MODE_FORMSERV' do
        config.read_mode = described_class::READ_MODE_FORMSERV
        expect(config.read_mode_active_record?).to be false
      end
    end
  end

  describe 'default values' do
    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Verify default mode values from database
    # Impact: Ensures safe defaults for new configurations
    let(:config) { described_class.create!(account_id: account.id, module_name: 'default_test') }

    it 'defaults write_mode to MODE_ACTIVE_RECORD (0)' do
      expect(config.write_mode).to eq(described_class::MODE_ACTIVE_RECORD)
    end

    it 'defaults read_mode to READ_MODE_ACTIVE_RECORD (0)' do
      expect(config.read_mode).to eq(described_class::READ_MODE_ACTIVE_RECORD)
    end
  end

  describe 'mode transition scenarios' do
    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Verify mode combinations for migration phases
    # Impact: Ensures correct behavior during phased rollout
    let(:config) { described_class.new(account_id: account.id, module_name: 'migration_test') }

    context 'Phase 1: ActiveRecord only (initial state)' do
      before do
        config.write_mode = described_class::MODE_ACTIVE_RECORD
        config.read_mode = described_class::READ_MODE_ACTIVE_RECORD
      end

      it 'writes only to ActiveRecord' do
        expect(config.write_mode_active_record?).to be true
        expect(config.write_mode_formserv?).to be false
      end

      it 'reads from ActiveRecord' do
        expect(config.read_mode_active_record?).to be true
        expect(config.read_mode_formserv?).to be false
      end
    end

    context 'Phase 2: Dual-write, read from ActiveRecord' do
      before do
        config.write_mode = described_class::MODE_BOTH
        config.read_mode = described_class::READ_MODE_ACTIVE_RECORD
      end

      it 'writes to both storages' do
        expect(config.write_mode_active_record?).to be true
        expect(config.write_mode_formserv?).to be true
        expect(config.write_mode_both?).to be true
      end

      it 'reads from ActiveRecord' do
        expect(config.read_mode_active_record?).to be true
        expect(config.read_mode_formserv?).to be false
      end
    end

    context 'Phase 3: Dual-write, read from Formserv' do
      before do
        config.write_mode = described_class::MODE_BOTH
        config.read_mode = described_class::READ_MODE_FORMSERV
      end

      it 'writes to both storages' do
        expect(config.write_mode_active_record?).to be true
        expect(config.write_mode_formserv?).to be true
      end

      it 'reads from Formserv' do
        expect(config.read_mode_active_record?).to be false
        expect(config.read_mode_formserv?).to be true
      end
    end

    context 'Phase 4: Formserv only (final state)' do
      before do
        config.write_mode = described_class::MODE_FORMSERV
        config.read_mode = described_class::READ_MODE_FORMSERV
      end

      it 'writes only to Formserv' do
        expect(config.write_mode_active_record?).to be false
        expect(config.write_mode_formserv?).to be true
        expect(config.write_mode_formserv_only?).to be true
      end

      it 'reads from Formserv' do
        expect(config.read_mode_formserv?).to be true
      end
    end
  end

  describe 'predicate coverage (persisted record)' do
    # Ensures all predicate method bodies (lines 24, 28, 32, 37, 42, 47, 51) are executed
    let!(:config) { described_class.create!(account_id: account.id, module_name: 'coverage_test') }

    it 'covers write_mode_active_record_only? (line 24)' do
      config.update_column(:write_mode, described_class::MODE_ACTIVE_RECORD)
      config.reload
      expect(config.write_mode_active_record_only?).to be true
    end

    it 'covers write_mode_both? (line 28)' do
      config.update_column(:write_mode, described_class::MODE_BOTH)
      config.reload
      expect(config.write_mode_both?).to be true
    end

    it 'covers write_mode_formserv_only? (line 32)' do
      config.update_column(:write_mode, described_class::MODE_FORMSERV)
      config.reload
      expect(config.write_mode_formserv_only?).to be true
    end

    it 'covers write_mode_formserv? both branches (line 37)' do
      config.update_column(:write_mode, described_class::MODE_BOTH)
      config.reload
      expect(config.write_mode_formserv?).to be true
      config.update_column(:write_mode, described_class::MODE_FORMSERV)
      config.reload
      expect(config.write_mode_formserv?).to be true
    end

    it 'covers write_mode_active_record? both branches (line 42)' do
      config.update_column(:write_mode, described_class::MODE_ACTIVE_RECORD)
      config.reload
      expect(config.write_mode_active_record?).to be true
      config.update_column(:write_mode, described_class::MODE_BOTH)
      config.reload
      expect(config.write_mode_active_record?).to be true
    end

    it 'covers read_mode_formserv? (line 47)' do
      config.update_column(:read_mode, described_class::READ_MODE_FORMSERV)
      config.reload
      expect(config.read_mode_formserv?).to be true
    end

    it 'covers read_mode_active_record? (line 51)' do
      config.update_column(:read_mode, described_class::READ_MODE_ACTIVE_RECORD)
      config.reload
      expect(config.read_mode_active_record?).to be true
    end
  end

  describe 'persistence' do
    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Verify record can be saved and retrieved
    # Impact: Basic CRUD functionality
    it 'persists configuration to database' do
      config = described_class.create!(
        account_id: account.id,
        module_name: 'persist_test',
        write_mode: described_class::MODE_BOTH,
        read_mode: described_class::READ_MODE_FORMSERV
      )

      reloaded = described_class.find(config.id)
      expect(reloaded.module_name).to eq('persist_test')
      expect(reloaded.write_mode).to eq(described_class::MODE_BOTH)
      expect(reloaded.read_mode).to eq(described_class::READ_MODE_FORMSERV)
    end

    it 'updates mode values' do
      config = described_class.create!(account_id: account.id, module_name: 'update_test')

      config.update!(write_mode: described_class::MODE_FORMSERV)
      expect(config.reload.write_mode).to eq(described_class::MODE_FORMSERV)
    end
  end
end
