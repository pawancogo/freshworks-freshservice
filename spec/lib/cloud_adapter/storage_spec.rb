# frozen_string_literal: true
require 'spec_helper'

RSpec.describe CloudAdapter::Storage, type: :helper do
  describe '#get_client' do
    context 'when region is not provided' do
      it 'calls CloudWrapper::Storage.get_client with aws provider and nil region' do
        expect(CloudWrapper::Storage).to receive(:get_client).with('aws', nil)
        response = described_class.get_client
        expect(response).to be_nil
      end
    end

    context 'when region is provided' do
      let(:region) { 'us-east-1' }

      it 'calls CloudWrapper::Storage.get_client with aws provider and specified region' do
        expect(CloudWrapper::Storage).to receive(:get_client).with('aws', region)
        response = described_class.get_client(region)
        expect(response).to be_nil
      end
    end
  end
end
