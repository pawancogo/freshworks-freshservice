# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Rts::PushToRts, type: :unit do
  let(:params) { { channel_name: 'test', ti: 'test-123', message: 'test' } }
  let(:service) { described_class.new(params: params) }
  let(:sender) { double('sender') }

  before do
    allow(::Rts::Sender).to receive(:new).and_return(sender)
    allow(service).to receive(:sleep)
  end

  describe '#call' do
    it 'returns immediately on 200 success' do
      response = double(status: 200)
      expect(sender).to receive(:call).once.and_return(response)
      expect(service.call).to eq(response)
    end

    it 'retries 5xx errors with exponential backoff' do
      error_response = double(status: 503)
      success_response = double(status: 200)
      expect(sender).to receive(:call).twice.and_return(error_response, success_response)
      expect(service).to receive(:sleep).with(0.5)
      expect(service.call).to eq(success_response)
    end

    it 'stops after MAX_RETRIES attempts' do
      error_response = double(status: 500)
      expect(sender).to receive(:call).exactly(4).times.and_return(error_response)
      service.call
    end

    it 'does not retry 4xx errors' do
      response = double(status: 404)
      expect(sender).to receive(:call).once.and_return(response)
      expect(service).not_to receive(:sleep)
      service.call
    end
  end

  describe '#success?' do
    it 'returns true only for 200' do
      expect(service.send(:success?, double(status: 200))).to be true
      expect(service.send(:success?, double(status: 201))).to be false
      expect(service.send(:success?, nil)).to be false
    end
  end

  describe '#should_retry?' do
    it 'retries 5xx within limit' do
      response = double(status: 503)
      expect(service.send(:should_retry?, response, 0)).to be true
      expect(service.send(:should_retry?, response, 3)).to be false
    end

    it 'does not retry non-5xx' do
      expect(service.send(:should_retry?, double(status: 404), 0)).to be false
      expect(service.send(:should_retry?, double(status: 200), 0)).to be false
      expect(service.send(:should_retry?, nil, 0)).to be false
    end
  end

  describe 'context configuration' do
    it 'uses default context_type' do
      allow(sender).to receive(:call).and_return(double(status: 200))
      expect(::Rts::Sender).to receive(:new).with(
        context: hash_including(context_type: 'portal-va'),
        message: 'test'
      )
      service.call
    end

    it 'uses custom context_type when provided' do
      custom_service = described_class.new(params: params.merge(context_type: 'custom'))
      allow(sender).to receive(:call).and_return(double(status: 200))
      expect(::Rts::Sender).to receive(:new).with(
        context: hash_including(context_type: 'custom'),
        message: 'test'
      )
      custom_service.call
    end
  end
end
