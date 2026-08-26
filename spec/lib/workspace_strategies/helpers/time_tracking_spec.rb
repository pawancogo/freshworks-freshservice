# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::TimeTracking, type: :unit do
  describe '#fetch' do
    describe 'advanced_time_tracking' do
      context 'when account_mode is msp' do
        it 'returns true' do
          expect(described_class.fetch('advanced_time_tracking', account_mode: 'msp')).to eq(true)
        end
      end

      context 'when account_mode is itsm' do
        it 'returns false' do
          expect(described_class.fetch('advanced_time_tracking', account_mode: 'itsm')).to eq(false)
        end
      end
    end

    describe 'mode' do
      context 'when account_mode is msp' do
        it 'returns true for msp mode check' do
          expect(described_class.fetch('mode', :msp, account_mode: 'msp')).to eq(true)
        end

        it 'returns false for itsm mode check' do
          expect(described_class.fetch('mode', :itsm, account_mode: 'msp')).to eq(false)
        end
      end

      context 'when account_mode is itsm' do
        it 'returns true for itsm mode check' do
          expect(described_class.fetch('mode', :itsm, account_mode: 'itsm')).to eq(true)
        end

        it 'returns false for msp mode check' do
          expect(described_class.fetch('mode', :msp, account_mode: 'itsm')).to eq(false)
        end
      end
    end

    describe 'allowed_fields' do
      context 'when account_mode is msp' do
        it 'returns MSP_TIME_ENTRY_FIELDS' do
          expect(described_class.fetch('allowed_fields', account_mode: 'msp')).to eq(TimeTracking::Constants::TimeEntry::MSP_TIME_ENTRY_FIELDS)
        end
      end

      context 'when account_mode is itsm' do
        it 'returns ESM_TIME_ENTRY_FIELDS' do
          expect(described_class.fetch('allowed_fields', account_mode: 'itsm')).to eq(TimeTracking::Constants::TimeEntry::ESM_TIME_ENTRY_FIELDS)
        end
      end
    end
  end
end
