# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Errors::CustomError, type: :unit do
  let(:message) { "An error occurred" }
  let(:code) { "custom_error_code" }
  let(:status) { :unprocessable_entity }

  subject { described_class.new(message, code, status) }

  describe '#initialize' do
    it 'sets the message' do
      expect(subject.message).to eq(message)
    end

    it 'sets the code' do
      expect(subject.code).to eq(code)
    end

    it 'sets the status' do
      expect(subject.status).to eq(status)
    end
  end
end
