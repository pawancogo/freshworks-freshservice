# frozen_string_literal: true

require 'rails_helper'

module WorkflowService
  RSpec.describe CacheUpdateService, type: :service do
    let(:account) { instance_double(Account, id: 123) }
    let(:proxy) { instance_double(Proxy) }
    let(:response) { double(success?: true) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Proxy).to receive(:new).and_return(proxy)
      allow(proxy).to receive(:call).and_return(response)
    end

    describe '#perform' do
      it 'calls update_cache' do
        service = described_class.new
        expect(service).to receive(:update_cache)
        service.perform({})
      end
    end

    describe '#update_cache' do
      let(:waas_endpoint) { 'https://example.com' }
      let(:expected_url) { "#{waas_endpoint}/api/channel/automator/orchestration/refresh_cache" }

      before do
        stub_const('WAAS_MGMT_CONFIG', { 'endpoint' => waas_endpoint })
      end

      it 'calls Proxy.new with the correct URL and parameters' do
        service = described_class.new
        service.perform({})
        expect(Proxy).to have_received(:new).with(hash_including(url: a_string_matching(%r{api/channel/automator/orchestration/refresh_cache})))
        expect(proxy).to have_received(:call)
      end
    end

    describe 'Error Handling' do
      before do
        allow(proxy).to receive(:call).and_raise(StandardError, 'Something went wrong')
      end

      it 'raises an error if Proxy#call fails' do
        service = described_class.new
        expect { service.perform({}) }.to raise_error(StandardError, 'Something went wrong')
      end
    end
  end
end
