# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ticket::Suggest::InitiatingChangesValidation do
  subject { described_class.new(params) }

  let(:params) do
    {
      id: Faker::Number.number.to_i,
      ids: 5.times.map { Faker::Number.number(digits: 3).to_i },
      include: 'requester'
    }
  end

  describe '#validate :ids' do
    context 'when ids are valid' do
      it { is_expected.to be_valid }
    end

    context 'when ids contain negative numbers' do
      before { params[:ids] = 5.times.map { Faker::Number.negative.to_i } }
      it { is_expected.not_to be_valid }
    end

    context 'when ids contain string' do
      before { params[:ids] = 5.times.map { Faker::Lorem.word } }
      it { is_expected.not_to be_valid }
    end

    context 'when ids is empty' do
      before { params[:ids] = nil }
      it { is_expected.not_to be_valid }
    end
  end

  describe '#validate :include' do
    context 'when include is valid' do
      it { is_expected.to be_valid }
    end

    context 'when include is random word' do
      before { params[:include] = Faker::Lorem.word }
      it { is_expected.not_to be_valid }
    end

    context 'when include is empty' do
      before { params[:include] = nil }
      it { is_expected.to be_valid }
    end

    context 'when include is integer' do
      before { params[:include] = Faker::Number.number }
      it { is_expected.not_to be_valid }
    end
  end
end
