# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TimeOff::RequestDelegator, type: :model do
  let(:user_id) { 1 }
  let(:start_date) { Time.zone.now + 1.day }
  let(:end_date) { Time.zone.now + 2.days }
  let(:request) { double('TimeOff::Request', user_id: user_id, start_date: start_date, end_date: end_date, changed_attributes: {}) }
  let(:delegator) { described_class.new(request) }

  before do
    allow(TimeOff::UserValidator).to receive(:valid_user?).and_return(true)
  end

  describe '#valid_user?' do
    context 'when the user is valid' do
      it 'does not add errors' do
        delegator.valid?
        expect(delegator.errors[:user_id]).to be_empty
      end
    end

    context 'when the user is invalid' do
      it 'adds an error to user_id' do
        allow(TimeOff::UserValidator).to receive(:valid_user?).and_return(false)
        delegator.valid?
        expect(delegator.errors[:user_id].first).to include('Agent ID is invalid')
      end
    end
  end

  describe '#start_and_end_date' do
    context 'when start_date is before end_date' do
      it 'does not add errors' do
        delegator.valid?
        expect(delegator.errors[:end_date]).to be_empty
      end
    end

  end

  describe '#valid_edit?' do
    context 'when the request has not started' do
      it 'does not add errors' do
        delegator.valid?(:update)
        expect(delegator.errors[:base]).to be_empty
      end
    end

    context 'when end_date is in the past' do
      let(:start_date) { Time.zone.now - 3.days }
      let(:end_date) { Time.zone.now - 1.day }

      it 'adds an error to base' do
        delegator.valid?(:update)
        expect(delegator.errors.errors.first.type).to eq(:cannot_edit)
      end
    end

    context 'when end_date is in the future' do
      it 'does not add errors' do
        delegator.valid?(:update)
        expect(delegator.errors[:base]).to be_empty
      end
    end
  end

  describe '#valid_delete?' do
    context 'when start_date is in the future' do
      it 'does not add errors' do
        delegator.valid?(:destroy)
        expect(delegator.errors[:base]).to be_empty
      end
    end

    context 'when start_date is in the past' do
      let(:start_date) { Time.zone.now - 1.day }

      it 'adds an error to base' do
        delegator.valid?(:destroy)
        expect(delegator.errors.errors.first.type).to eq(:cannot_destroy)
      end
    end
  end
end
