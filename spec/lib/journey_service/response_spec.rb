# frozen_string_literal: true

require 'spec_helper'

# rubocop:disable all
RSpec.describe JourneyService::Response do
  let(:typhoeus_response) { double('Typhoeus::Response') }
  let(:response_headers) { { 'Content-Type' => 'application/json' } }
  let(:response_code) { 200 }
  let(:request_double) { double('Request') }

  before do
    allow(typhoeus_response).to receive(:headers).and_return(response_headers)
    allow(typhoeus_response).to receive(:code).and_return(response_code)
    allow(typhoeus_response).to receive(:timed_out?).and_return(false)
    allow(typhoeus_response).to receive(:request).and_return(request_double)
  end

  describe '#initialize' do
    context 'with valid JSON response' do
      let(:response_body) { '{"key": "value"}' }
      
      before do
        allow(typhoeus_response).to receive(:body).and_return(response_body)
      end

      it 'sets response object' do
        response = described_class.new(typhoeus_response)
        expect(response.response_object).to eq(typhoeus_response)
      end

      it 'parses JSON data' do
        response = described_class.new(typhoeus_response)
        expect(response.data).to eq({ 'key' => 'value' })
      end
    end

    context 'with blank response' do
      before do
        allow(typhoeus_response).to receive(:body).and_return('')
      end

      it 'returns empty array for data' do
        response = described_class.new(typhoeus_response)
        expect(response.data).to eq([])
      end
    end

    context 'with invalid JSON' do
      before do
        allow(typhoeus_response).to receive(:body).and_return('invalid json')
      end

      it 'returns empty hash for data' do
        response = described_class.new(typhoeus_response)
        expect(response.data).to eq({})
      end
    end
  end

  describe 'delegated methods' do
    let(:response) { described_class.new(typhoeus_response) }
    before { allow(typhoeus_response).to receive(:body).and_return('{}') }

    it 'delegates headers' do
      expect(response.headers).to eq(response_headers)
    end

    it 'delegates code' do
      expect(response.code).to eq(response_code)
    end

    it 'delegates timed_out?' do
      expect(response.timed_out?).to be false
    end

    it 'delegates request' do
      expect(response.request).to eq(request_double)
    end

    it 'delegates body' do
      expect(typhoeus_response).to receive(:body)
      response.body
    end
  end
end
# rubocop:enable all
