# frozen_string_literal: true
require 'spec_helper'

RSpec.describe TimeOff::RequestValidation, type: :model do
  let(:valid_params) do
    {
      start_date: DateTime.now,
      end_date: DateTime.now + 1,
      user_id: 1,
      requested_by_id: 2
    }
  end

  let(:invalid_params) do
    {
      start_date: nil,
      end_date: nil,
      user_id: -1,
      requested_by_id: 'invalid'
    }
  end

  describe 'validations' do
    context 'with valid params' do
      it 'is valid' do
        validation = described_class.new(valid_params)
        expect(validation).to be_valid
      end
    end

    context 'with invalid params' do
      it 'is invalid without start_date' do
        validation = described_class.new(valid_params.merge(start_date: nil))
        expect(validation).not_to be_valid
        expect(validation.errors[:start_date]).to include('It should not be blank as this is a mandatory field')
      end

      it 'is invalid without end_date' do
        validation = described_class.new(valid_params.merge(end_date: nil))
        expect(validation).not_to be_valid
        expect(validation.errors[:end_date]).to include('It should not be blank as this is a mandatory field')
      end

      it 'is invalid with non-integer user_id' do
        validation = described_class.new(valid_params.merge(user_id: 'invalid'))
        expect(validation).not_to be_valid
        expect(validation.errors[:user_id]).to include('It should be of type Positive Integer')
      end

      it 'is invalid with negative user_id' do
        validation = described_class.new(valid_params.merge(user_id: -1))
        expect(validation).not_to be_valid
        expect(validation.errors[:user_id]).to include('It should be of type Positive Integer')
      end

      it 'is invalid with non-integer requested_by_id' do
        validation = described_class.new(valid_params.merge(requested_by_id: 'invalid'))
        expect(validation).not_to be_valid
        expect(validation.errors[:requested_by_id]).to include('It should be of type Positive Integer')
      end
    end
  end
end
