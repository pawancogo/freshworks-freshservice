# frozen_string_literal: true

require_relative '../../spec_helper'

# Exercises Ticket::TicketFilterQueryHashValidation's xla_score / xla_score_level
# branches directly (unit-style) to avoid bloating the already-slow
# ticket_filters_controller_spec.rb with controller-layer overhead.
RSpec.describe Ticket::TicketFilterQueryHashValidation, type: :unit do
  before do
    allow(Account.current).to receive(:itsm_ticket_xla_policy?).and_return(flag_enabled)
  end

  let(:flag_enabled) { true }
  let(:custom_field_names) { [] }
  let(:advanced) { false }

  subject(:validator) { described_class.new(query, custom_field_names, advanced) }

  describe 'xla_score_level condition (basic filter)' do
    context 'when itsm_ticket_xla_policy is enabled' do
      context 'with valid level values' do
        let(:query) do
          { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: %w[poor good] }
        end

        it { is_expected.to be_valid }
      end

      context 'with invalid level values' do
        let(:query) do
          { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: %w[poor invalid_level] }
        end

        it 'is invalid with level-specific error' do
          expect(validator).not_to be_valid
          expect(validator.errors[:value].join).to include('invalid score level')
        end
      end
    end

    context 'when itsm_ticket_xla_policy is disabled' do
      let(:flag_enabled) { false }
      let(:query) do
        { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: %w[poor good] }
      end

      it 'rejects the condition via the feature-flag guard' do
        expect(validator).not_to be_valid
        expect(validator.errors[:condition]).to be_present
      end
    end
  end

  describe 'xla_score_level condition (advanced filter)' do
    let(:advanced) { true }

    context 'when itsm_ticket_xla_policy is enabled' do
      context 'with is_not_in and valid levels' do
        let(:query) do
          { condition: 'xla_score_level', operator: 'is_not_in', type: 'default', value: %w[good excellent] }
        end

        it { is_expected.to be_valid }
      end

      context 'with values not matching any known level' do
        let(:query) do
          { condition: 'xla_score_level', operator: 'is_in', type: 'default', value: %w[POOR BAD] }
        end

        it 'is invalid with level-specific error' do
          expect(validator).not_to be_valid
          expect(validator.errors[:value].join).to include('invalid score level')
        end
      end
    end
  end

  describe 'xla_score condition (advanced filter)' do
    let(:advanced) { true }

    context 'when itsm_ticket_xla_policy is enabled' do
      context 'with integer value in range' do
        let(:query) do
          { condition: 'xla_score', operator: 'is_greater_than_or_equal', type: 'default', value: '50' }
        end

        it { is_expected.to be_valid }
      end

      context 'with float value in range' do
        let(:query) do
          { condition: 'xla_score', operator: 'is', type: 'default', value: '72.5' }
        end

        it { is_expected.to be_valid }
      end

      context 'with boundary float values 0.0 and 100.0' do
        %w[0 0.0 100 100.0].each do |boundary|
          context "value=#{boundary.inspect}" do
            let(:query) do
              { condition: 'xla_score', operator: 'is', type: 'default', value: boundary }
            end

            it { is_expected.to be_valid }
          end
        end
      end

      context 'with non-numeric value' do
        let(:query) do
          { condition: 'xla_score', operator: 'is', type: 'default', value: 'abc' }
        end

        it 'is invalid for xla_score' do
          expect(validator).not_to be_valid
          expect(validator.errors[:value].join).to include('is invalid for xla_score')
        end
      end

      context 'with value above 100' do
        let(:query) do
          { condition: 'xla_score', operator: 'is', type: 'default', value: '150.5' }
        end

        it 'is invalid for xla_score' do
          expect(validator).not_to be_valid
          expect(validator.errors[:value].join).to include('is invalid for xla_score')
        end
      end

      context 'with negative value' do
        let(:query) do
          { condition: 'xla_score', operator: 'is', type: 'default', value: '-0.1' }
        end

        it 'is invalid for xla_score' do
          expect(validator).not_to be_valid
          expect(validator.errors[:value].join).to include('is invalid for xla_score')
        end
      end

      context 'with empty string' do
        let(:query) do
          { condition: 'xla_score', operator: 'is', type: 'default', value: '' }
        end

        it 'is invalid for xla_score' do
          expect(validator).not_to be_valid
        end
      end
    end

    context 'when itsm_ticket_xla_policy is disabled' do
      let(:flag_enabled) { false }
      let(:query) do
        { condition: 'xla_score', operator: 'is', type: 'default', value: '50' }
      end

      it 'rejects the condition via the feature-flag guard' do
        expect(validator).not_to be_valid
        expect(validator.errors[:condition]).to be_present
      end
    end
  end
end
