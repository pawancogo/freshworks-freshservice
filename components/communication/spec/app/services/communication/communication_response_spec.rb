# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Communication::CommunicationResponse do
  it 'sets the success, item, and error_options_present instance variables' do
    success_status = true
    response_object = { message: 'Hello, world!' }
    error_options_present = false

    communication_response = described_class.new(success_status, response_object, error_options_present)

    expect(communication_response.success).to eq(success_status)
    expect(communication_response.item).to eq(response_object)
    expect(communication_response.error_options_present).to eq(error_options_present)
  end

  describe '#success?' do
    context 'when success is true' do
      it 'returns true' do
        communication_response = described_class.new(true, nil)
        expect(communication_response.success?).to be(true)
        expect(communication_response.status).to be(:created)
      end
    end

    context 'when success is false' do
      it 'returns false' do
        communication_response = described_class.new(false, nil, false, :unprocessable_entity)
        expect(communication_response.success?).to be(false)
        expect(communication_response.status).to be(:unprocessable_entity)
      end
    end
  end
end
