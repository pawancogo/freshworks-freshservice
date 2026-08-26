# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApprovalDelegateDelegator do
  include JsonPattern

  let(:users) { (1..(@users_count || 2)).inject([]) { |result| result << add_new_user(@account) } }

  let(:current_user) { users.first }
  let(:delegatee) { users.last }
  let(:start_date) { Time.zone.now }
  let(:end_date) { Time.zone.now + 1.day }
  let(:notes) { 'This is a test note' }
  let(:base_params) do
    {
      delegatee_id: delegatee.id,
      start_date: start_date,
      end_date: end_date,
      notes: notes,
      user_id: current_user.id
    }
  end

  describe 'validations' do
    context 'when all parameters are valid' do
      it 'is valid' do
        subject = described_class.new(base_params)
        expect(subject).to be_valid
      end
    end

    describe '#delegatee_id validation' do
      context 'when delegatee_id is not a number' do
        it 'is invalid' do
          params = base_params.merge(delegatee_id: 'not-a-number')
          subject = described_class.new(params)
          expect(subject).not_to be_valid
          expect(subject.errors[:delegatee_id]).to be_present
        end
      end

      context 'when delegatee_id is not positive' do
        it 'is invalid' do
          params = base_params.merge(delegatee_id: 0)
          subject = described_class.new(params)
          expect(subject).not_to be_valid
          expect(subject.errors[:delegatee_id]).to be_present
        end
      end

      context 'when delegatee does not exist' do
        it 'is invalid' do
          params = base_params.merge(delegatee_id: 999999)
          subject = described_class.new(params)
          expect(subject).not_to be_valid
          expect(subject.errors[:delegatee_id]).to be_present
        end
      end
    end

    describe '#notes validation' do
      context 'when notes is not a string' do
        it 'is invalid' do
          params = base_params.merge(notes: 12345)
          subject = described_class.new(params)
          expect(subject).not_to be_valid
          expect(subject.errors[:notes]).to be_present
        end
      end

      context 'when notes is nil' do
        it 'is valid' do
          params = base_params.merge(notes: nil)
          subject = described_class.new(params)
          expect(subject).to be_valid
        end
      end
    end

    describe '#start_date validation' do
      context 'when start_date is nil' do
        it 'is invalid' do
          params = base_params.merge(start_date: nil)
          subject = described_class.new(params)
          expect(subject).not_to be_valid
          expect(subject.errors[:start_date]).to be_present
        end
      end

      context 'when start_date is not a valid date' do
        it 'is invalid' do
          # Let the date validator run first, which will catch the invalid date
          # and prevent the comparison error
          params = base_params.merge(start_date: 'not-a-date', end_date: nil)
          subject = described_class.new(params)
          expect(subject).not_to be_valid
          expect(subject.errors[:start_date]).to be_present
        end
      end
    end

    describe '#end_date validation' do
      context 'when end_date is nil' do
        it 'is valid' do
          params = base_params.merge(end_date: nil)
          subject = described_class.new(params)
          expect(subject).to be_valid
        end
      end

      context 'when end_date is not a valid date' do
        it 'is invalid' do
          # Let the date validator run first, which will catch the invalid date
          # and prevent the comparison error
          params = base_params.merge(end_date: 'not-a-date', start_date: nil)
          subject = described_class.new(params)
          expect(subject).not_to be_valid
          expect(subject.errors[:end_date]).to be_present
        end
      end

      context 'when end_date is before start_date' do
        it 'is invalid' do
          params = base_params.merge(
            start_date: 2.days.from_now,
            end_date: 1.day.from_now
          )
          subject = described_class.new(params)
          expect(subject).not_to be_valid
          expect(subject.errors[:end_date]).to be_present
        end
      end
    end

    describe '#start_date and #end_date validation when dates are not valid date objects' do
      context 'when start_date is not a valid date object' do
        it 'skips end_date comparison validation' do
          params = base_params.merge(
            start_date: 'invalid-date-object',
            end_date: Time.zone.now + 1.day
          )
          subject = described_class.new(params)
          # This would normally add an error for start_date greater than end_date
          # but since start_date is not a valid date object, this validation
          # should be skipped and only the date_time validator should add an error
          expect(subject).not_to be_valid
          expect(subject.errors[:start_date]).to be_present
          expect(subject.errors[:end_date]).not_to include(:start_date_greater)
        end
      end

      context 'when end_date is not a valid date object' do
        it 'skips end_date comparison validation' do
          params = base_params.merge(
            start_date: Time.zone.now,
            end_date: 'invalid-date-object'
          )
          subject = described_class.new(params)
          # This would normally validate if start_date > end_date
          # but since end_date is not a valid date object, this validation
          # should be skipped and only the date_time validator should add an error
          expect(subject).not_to be_valid
          expect(subject.errors[:end_date]).to be_present
          expect(subject.errors[:end_date]).not_to include(:start_date_greater)
        end
      end
    end
  end

  describe '#as_hash' do
    it 'returns a hash with the expected keys' do
      subject = described_class.new(base_params)
      result = subject.as_hash

      expected_keys = [:delegatee_id, :start_date, :end_date, :notes, :user_id]
      expect(result.keys).to match_array(expected_keys)

      expected_keys.each do |key|
        expect(result[key]).to eq(base_params[key])
      end
    end
  end
end
