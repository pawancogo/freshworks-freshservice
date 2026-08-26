# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AgentsBulkActionsDelegator, type: :validation do
  let(:account) { double('Account') }
  let(:work_schedules) { double('WorkScheduleAssociation') }
  let(:work_schedule) { double('WorkSchedule', id: 123) }
  let(:valid_params) { { work_schedule_id: 123 } }
  let(:invalid_params) { { work_schedule_id: 999 } }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:work_schedules).and_return(work_schedules)
  end

  describe '#initialize' do
    it 'sets work_schedule_id from params' do
      delegator = described_class.new(valid_params)
      expect(delegator.work_schedule_id).to eq(123)
    end

    it 'handles params without work_schedule_id' do
      delegator = described_class.new({})
      expect(delegator.work_schedule_id).to be_nil
    end

    it 'raises error when params is nil' do
      expect { described_class.new(nil) }.to raise_error(NoMethodError)
    end
  end

  describe 'validation' do
    context 'when work_schedule_id is present' do
      it 'runs validate_work_schedule_id validation' do
        delegator = described_class.new(valid_params)
        expect(delegator).to receive(:validate_work_schedule_id)
        delegator.valid?
      end
    end

    context 'when work_schedule_id is not present' do
      it 'does not run validate_work_schedule_id validation' do
        delegator = described_class.new({})
        expect(delegator).not_to receive(:validate_work_schedule_id)
        delegator.valid?
      end

      it 'is valid' do
        delegator = described_class.new({})
        expect(delegator).to be_valid
      end
    end
  end

  describe '#validate_work_schedule_id' do
    context 'when work schedule exists' do
      before do
        allow(work_schedules).to receive(:find_by).with(id: 123).and_return(work_schedule)
      end

      it 'does not add any errors' do
        delegator = described_class.new(valid_params)
        delegator.valid?
        expect(delegator.errors[:work_schedule_id]).to be_empty
      end

      it 'is valid' do
        delegator = described_class.new(valid_params)
        expect(delegator).to be_valid
      end
    end

    context 'when work schedule does not exist' do
      before do
        allow(work_schedules).to receive(:find_by).with(id: 999).and_return(nil)
      end

      it 'adds work_schedule_not_found error' do
        delegator = described_class.new(invalid_params)
        delegator.valid?
        expect(delegator.errors[:work_schedule_id]).to include(
          delegator.errors.generate_message(:work_schedule_id, :work_schedule_not_found,
            work_schedule_id: 999,
            message: 'Work schedule with ID 999 not found'
          )
        )
      end

      it 'is not valid' do
        delegator = described_class.new(invalid_params)
        expect(delegator).not_to be_valid
      end

      it 'includes correct error details' do
        delegator = described_class.new(invalid_params)
        delegator.valid?
        error = delegator.errors[:work_schedule_id].first

        expect(error).to include('Work schedule with ID 999 not found')
        expect(delegator.errors.details[:work_schedule_id].first[:work_schedule_id]).to eq(999)
      end
    end

    context 'when work_schedule_id is nil' do
      it 'does not run validation' do
        delegator = described_class.new({ work_schedule_id: nil })
        expect(delegator).not_to receive(:validate_work_schedule_id)
        delegator.valid?
      end

      it 'is valid' do
        delegator = described_class.new({ work_schedule_id: nil })
        expect(delegator).to be_valid
      end
    end

    context 'when work_schedule_id is 0' do
      before do
        allow(work_schedules).to receive(:find_by).with(id: 0).and_return(nil)
      end

      it 'adds error for invalid work schedule' do
        delegator = described_class.new({ work_schedule_id: 0 })
        delegator.valid?
        expect(delegator).not_to be_valid
        expect(delegator.errors[:work_schedule_id]).to be_present
      end
    end
  end

  describe 'error message format' do
    context 'when work schedule not found' do
      before do
        allow(work_schedules).to receive(:find_by).with(id: 456).and_return(nil)
      end

      it 'includes work_schedule_id in error details' do
        delegator = described_class.new({ work_schedule_id: 456 })
        delegator.valid?
        error_details = delegator.errors.details[:work_schedule_id].first
        expect(error_details[:work_schedule_id]).to eq(456)
      end
    end
  end

  describe 'edge cases' do
    context 'with string work_schedule_id' do
      before do
        allow(work_schedules).to receive(:find_by).with(id: '123').and_return(work_schedule)
      end

      it 'converts string to integer and validates' do
        delegator = described_class.new({ work_schedule_id: '123' })
        expect(delegator).to be_valid
      end
    end

    context 'with very large work_schedule_id' do
      let(:large_id) { 999999999 }

      before do
        allow(work_schedules).to receive(:find_by).with(id: large_id).and_return(nil)
      end

      it 'handles large IDs correctly' do
        delegator = described_class.new({ work_schedule_id: large_id })
        delegator.valid?
        expect(delegator).not_to be_valid
        expect(delegator.errors[:work_schedule_id]).to be_present
      end
    end
  end

  describe 'inheritance and mixins' do
    it 'inherits from BaseDelegator' do
      expect(described_class.superclass).to eq(BaseDelegator)
    end

    it 'includes ActiveModel::Validations' do
      expect(described_class.included_modules).to include(ActiveModel::Validations)
    end

    it 'responds to validation methods' do
      delegator = described_class.new(valid_params)
      expect(delegator).to respond_to(:valid?)
      expect(delegator).to respond_to(:invalid?)
      expect(delegator).to respond_to(:errors)
    end
  end

  describe 'parameter handling' do
    it 'handles params with additional keys' do
      params_with_extra = valid_params.merge({ other_key: 'value', another_key: 456 })
      delegator = described_class.new(params_with_extra)
      expect(delegator.work_schedule_id).to eq(123)
    end

    it 'handles params with symbol keys' do
      params_with_symbols = { work_schedule_id: 123, other_key: 'value' }
      delegator = described_class.new(params_with_symbols)
      expect(delegator.work_schedule_id).to eq(123)
    end
  end
end
