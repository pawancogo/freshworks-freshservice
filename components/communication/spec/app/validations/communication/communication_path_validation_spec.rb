# frozen_string_literal: true

require_relative '../../../spec_helper'
RSpec.describe Communication::CommunicationPathValidation, type: :model do
  describe 'validations' do
    context 'when channel_type is not present' do
      let(:validation) { described_class.new({}) }

      it 'fails validation' do
        expect(validation).to be_invalid
        expect(validation.errors).to be_of_kind(:channel_type, :missing_field)
      end
    end

    context 'when channel_type is not a valid handler' do
      let(:validation) { described_class.new(channel_type: 'invalid_handler') }

      it 'fails validation' do
        expect(validation).to be_invalid
        expect(validation.errors).to be_of_kind(:channel_type, :not_included)
      end
    end

    context 'when channel_type is a valid handler' do
      let(:validation) { described_class.new(channel_type: Communication::Constants::CHANNEL_HANDLERS.keys.sample) }

      it 'passes validation' do
        expect(validation).to be_valid
      end
    end

    context 'when page is not a positive integer' do
      it 'fails validation for negative number' do
        validation = described_class.new(channel_type: Communication::Constants::CHANNEL_HANDLERS.keys.sample, page: -1)
        expect(validation).to be_invalid
        expect(validation.errors).to be_of_kind(:page, :datatype_mismatch)
      end

      it 'fails validation for zero' do
        validation = described_class.new(channel_type: Communication::Constants::CHANNEL_HANDLERS.keys.sample, page: 0)
        expect(validation).to be_invalid
        expect(validation.errors).to be_of_kind(:page, :datatype_mismatch)
      end

      it 'passes validation for positive integer' do
        validation = described_class.new(channel_type: Communication::Constants::CHANNEL_HANDLERS.keys.sample, page: 2)
        expect(validation).to be_valid
      end
    end

    context 'when per_page is not valid' do
      it 'fails validation for negative number' do
        validation = described_class.new(channel_type: Communication::Constants::CHANNEL_HANDLERS.keys.sample, per_page: -1)
        expect(validation).to be_invalid
        expect(validation.errors).to be_of_kind(:per_page, :per_page_invalid)
      end

      it 'fails validation for zero' do
        validation = described_class.new(channel_type: Communication::Constants::CHANNEL_HANDLERS.keys.sample, per_page: 0)
        expect(validation).to be_invalid
        expect(validation.errors).to be_of_kind(:per_page, :per_page_invalid)
      end

      it 'fails validation for exceeding max limit' do
        validation = described_class.new(channel_type: Communication::Constants::CHANNEL_HANDLERS.keys.sample, per_page: Communication::ZoomConstants::ZOOM_NON_DELETED_MEETINGS_LIMIT + 1)
        expect(validation).to be_invalid
        expect(validation.errors).to be_of_kind(:per_page, :per_page_invalid)
      end

      it 'passes validation for valid range' do
        validation = described_class.new(channel_type: Communication::Constants::CHANNEL_HANDLERS.keys.sample, per_page: 10)
        expect(validation).to be_valid
      end
    end
  end
end
