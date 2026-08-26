# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Message::Gchat::Notifier, type: :unit do
  describe 'MESSAGE_HANDLER' do
    it 'maps va_not_configured to VaNotConfigured handler' do
      expect(described_class::MESSAGE_HANDLER[:va_not_configured]).to eq(ServiceBot::Message::Gchat::VaNotConfigured)
    end

    it 'maps va_not_configured with string key via indifferent access' do
      expect(described_class::MESSAGE_HANDLER['va_not_configured']).to eq(ServiceBot::Message::Gchat::VaNotConfigured)
    end

    it 'defaults to Default handler for unknown keys' do
      expect(described_class::MESSAGE_HANDLER[:unknown_handler]).to eq(ServiceBot::Message::Gchat::Default)
    end
  end

  describe '#call' do
    let(:params) { { handler: :va_not_configured, message: 'test' } }
    let(:handler_instance) { instance_double(ServiceBot::Message::Gchat::VaNotConfigured, call: true) }
    let(:metrics_instance) { instance_double(VirtualAgent::Metrics, call: true) }

    before do
      allow(ServiceBot::Message::Gchat::VaNotConfigured).to receive(:new).and_return(handler_instance)
      allow(VirtualAgent::Metrics).to receive(:new).and_return(metrics_instance)
    end

    it 'delegates to the mapped handler and calls it' do
      described_class.new(params: params).call
      expect(ServiceBot::Message::Gchat::VaNotConfigured).to have_received(:new).with(params: params)
      expect(handler_instance).to have_received(:call)
    end

    it 'tracks va_not_configured metrics with gchat source' do
      described_class.new(params: params).call
      expect(VirtualAgent::Metrics).to have_received(:new).with(type: 'va_not_configured', params: params, source: :gchat)
      expect(metrics_instance).to have_received(:call)
    end

    context 'when handler is unknown (defaults to Default)' do
      let(:params) { { handler: :some_unknown, message: 'test' } }
      let(:default_instance) { instance_double(ServiceBot::Message::Gchat::Default, call: true) }

      before do
        allow(ServiceBot::Message::Gchat::Default).to receive(:new).and_return(default_instance)
      end

      it 'delegates to the Default handler' do
        described_class.new(params: params).call
        expect(ServiceBot::Message::Gchat::Default).to have_received(:new).with(params: params)
        expect(default_instance).to have_received(:call)
      end

      it 'still tracks metrics' do
        described_class.new(params: params).call
        expect(VirtualAgent::Metrics).to have_received(:new).with(type: 'va_not_configured', params: params, source: :gchat)
        expect(metrics_instance).to have_received(:call)
      end
    end

    context 'when handler key is a string' do
      let(:params) { { handler: 'va_not_configured', message: 'test' } }

      it 'resolves via indifferent access and delegates correctly' do
        described_class.new(params: params).call
        expect(ServiceBot::Message::Gchat::VaNotConfigured).to have_received(:new).with(params: params)
        expect(handler_instance).to have_received(:call)
      end
    end
  end

  describe '#initialize' do
    it 'stores the params' do
      params = { handler: :va_not_configured }
      notifier = described_class.new(params: params)
      expect(notifier.instance_variable_get(:@params)).to eq(params)
    end
  end
end
