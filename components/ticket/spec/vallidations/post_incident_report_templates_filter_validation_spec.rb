# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Ticket::PostIncidentReportTemplatesFilterValidation do
  include ::Ticket::TicketsTestHelper
  include Ticket::PostIncidentReportHelper

  describe '#call' do
    let(:params) { { action: 'index' } }

    it 'instantiates the corresponding validation class' do
      expect(described_class::Index).to receive(:new).with(params)
      described_class.call(params, params[:action])
    end
  end

  describe Ticket::PostIncidentReportTemplatesFilterValidation::Index, type: :model do

    subject { described_class.new(params) }

    let(:params) { { ticket_id: Faker::Number.number(digits: 8).to_i } }

    describe '#validate :ticket_id' do
      context 'when ticket_id is integer' do
        it 'passes validator' do
          validator = subject
          expect(validator.valid?).to be_truthy
        end
      end

      context 'when ticket_id is a string but a number' do
        let(:params) { { ticket_id: Faker::Number.number(digits: 8) } }

        it 'passes validator' do
          validator = subject
          expect(validator.valid?).to be_truthy
        end
      end

      context 'when ticket_id is invalid' do
        let(:params) { { ticket_id: Faker::Lorem.characters } }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:ticket_id, :datatype_mismatch)
        end
      end

      context 'when ticket_id is not passed' do
        let(:params) { {} }

        it 'fails validator' do
          validator = subject
          expect(validator.valid?).to be_falsey
          expect(validator.errors).to be_of_kind(:ticket_id, :missing_field)
        end
      end
    end
  end
end
