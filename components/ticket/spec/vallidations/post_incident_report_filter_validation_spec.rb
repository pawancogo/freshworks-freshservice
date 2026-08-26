# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Ticket::PostIncidentReportFilterValidation do
  describe '#validate :filter' do

    subject { described_class.new(params) }

    context 'when filter is valid' do
      let(:params) { { filter: Ticket::PostIncidentReport::FilterConstants::DEFAULT_VISIBLE_PIR_FILTERS.sample } }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when filter is invalid' do
      let(:params) { { filter: Faker::Lorem.characters } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end
  end

  describe '#validate :only' do

    subject { described_class.new(params) }

    context 'when only is valid' do
      let(:params) { { only: Ticket::PostIncidentReport::FilterConstants::PIR_VIEW_ONLY_TYPES.sample } }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when only is invalid' do
      let(:params) { { only: Faker::Lorem.characters } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end
  end

  describe '#validate :order_by' do

    subject { described_class.new(params) }

    context 'when order_by is valid' do
      let(:params) { { order_by: Ticket::PostIncidentReport::FilterConstants::PIR_ORDER_BY.sample } }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when order_by is invalid' do
      let(:params) { { order_by: Faker::Lorem.characters } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end
  end

  describe '#validate :page' do

    subject { described_class.new(params) }

    context 'when page is valid' do
      let(:params) { { page: Faker::Number.between(from: 1, to: 9) } }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when page is invalid character' do
      let(:params) { { page: Faker::Lorem.characters } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when page is invalid negative number' do
      let(:params) { { page: -Faker::Number.number(digits: 1) } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when page is zero' do
      let(:params) { { page: 0 } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end
  end

  describe '#validate :per_page' do

    subject { described_class.new(params) }

    context 'when per_page is valid' do
      let(:params) { { per_page: Faker::Number.between(from: 1, to: 9) } }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when per_page is invalid character' do
      let(:params) { { per_page: Faker::Lorem.characters } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when per_page is invalid negative number' do
      let(:params) { { per_page: -Faker::Number.number(digits: 1) } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when per_page is zero' do
      let(:params) { { per_page: 0 } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end
  end

  describe '#validate :offset' do

    subject { described_class.new(params) }

    context 'when offset is valid' do
      let(:params) { { offset: Faker::Number.between(from: 1, to: 9) } }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when offset is invalid character' do
      let(:params) { { offset: Faker::Lorem.characters } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when offset is invalid negative number' do
      let(:params) { { offset: -Faker::Number.number(digits: 1) } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when offset is zero' do
      let(:params) { { offset: 0 } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end
  end

  describe '#validate :order_type' do

    subject { described_class.new(params) }

    context 'when order_type is valid' do
      let(:params) { { order_type: ApiConstants::ORDER_TYPE.sample } }

      it 'passes validator' do
        validator = subject
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when order_type is invalid' do
      let(:params) { { order_type: Faker::Lorem.characters } }

      it 'fails validator' do
        validator = subject
        expect(validator.valid?).to be_falsey
      end
    end
  end
end
